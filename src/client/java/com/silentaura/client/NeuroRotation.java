package com.silentaura.client;

import com.google.gson.Gson;
import net.fabricmc.loader.api.FabricLoader;
import net.minecraft.client.Minecraft;
import net.minecraft.client.player.LocalPlayer;
import net.minecraft.util.Mth;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.phys.Vec3;

import java.io.IOException;
import java.io.Reader;
import java.io.Writer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Random;
import java.util.concurrent.ThreadLocalRandom;
import java.util.stream.Stream;

/**
 * Обучаемая ротация: небольшая нейросеть (MLP 10-24-24-2), обученная имитировать движения мыши игрока
 * при наведении на цель. Признаки берутся из состояния игры (угол до цели, дистанция, скорость цели,
 * предыдущие повороты, земля/кулдаун), без анализа пикселей экрана.
 *
 * Файлы моделей лежат рядом с логами: &lt;папка игры&gt;/silentaura-logs/neuro/&lt;имя&gt;.json
 */
public final class NeuroRotation {
    public static final int IN = 14;
    public static final int H = 24;
    public static final int OUT = 2;
    private static final int MAX_SAMPLES = 40000;
    private static final int MIN_SAMPLES = 400;
    private static final Gson GSON = new Gson();

    /** Данные модели (сериализуются в JSON). */
    public static final class Model {
        public String name;
        public int samples;
        public double loss;
        public double[][] w1 = new double[H][IN];
        public double[] b1 = new double[H];
        public double[][] w2 = new double[H][H];
        public double[] b2 = new double[H];
        public double[][] w3 = new double[OUT][H];
        public double[] b3 = new double[OUT];
        /** Сколько тиков игрок ждал после готовности кулдауна перед ударом (эмпирическое распределение). */
        public int[] attackSlack = new int[0];
        /** Профиль движений игрока: 95-й перцентиль скорости и ускорения (град/тик), доля смен направления. */
        public double speedP95;
        public double accelP95;
        public double dirChangeRate;
        public int sessions = 1;
    }

    private static Model active = null;
    private static NeuroGru.Model gru = null;
    private static NeuroPatterns.Model pat = null;
    private static int recKind = 0; // 0 = MLP, 1 = GRU, 2 = паттерны (neu3)
    private static float recPrevTargetX, recPrevTargetZ;
    private static boolean recGru = false;
    private static final List<Integer> episodeStarts = new ArrayList<>();
    private static boolean newEpisode = true;
    private static NeuroGru.Model recGruBase = null;

    // состояние инференса
    private static float prevErrYaw, prevErrPitch;
    private static final float[] infHist = new float[6];
    private static boolean infState = false;

    // состояние записи
    private static boolean recording = false;
    private static String recName = null;
    private static final List<float[]> samples = new ArrayList<>();
    private static final List<Integer> slackSamples = new ArrayList<>();
    private static boolean recHasPrev = false;
    private static float recPrevCamYaw, recPrevCamPitch, recPrevErrYaw, recPrevErrPitch;
    private static final float[] recHist = new float[6];
    private static Model recBase = null;
    private static int recReadyTicks = 0;
    private static float recPrevScale = 1.0f;
    private static int recTicksSinceAttack = 40;
    private static volatile boolean training = false;

    private NeuroRotation() {}

    // ---------------------------------------------------------------- файлы

    public static Path dir() {
        Path d = FabricLoader.getInstance().getGameDir().resolve("silentaura-logs").resolve("neuro");
        try {
            Files.createDirectories(d);
        } catch (IOException ignored) {
        }
        return d;
    }

    private static String safeName(String name) {
        return name.replaceAll("[^A-Za-z0-9_\\-]", "_");
    }

    public static List<String> listModels() {
        List<String> out = new ArrayList<>();
        try (Stream<Path> s = Files.list(dir())) {
            s.map(p -> p.getFileName().toString())
                    .filter(n -> n.endsWith(".json"))
                    .map(n -> n.substring(0, n.length() - 5))
                    .sorted()
                    .forEach(out::add);
        } catch (IOException ignored) {
        }
        return out;
    }

    private static boolean loadGru(String base) {
        Path p = dir().resolve(safeName(base) + ".gru.json");
        try (Reader r = Files.newBufferedReader(p, StandardCharsets.UTF_8)) {
            NeuroGru.Model m = GSON.fromJson(r, NeuroGru.Model.class);
            if (m == null || m.p == null || m.p.length != NeuroGru.NP) {
                return false;
            }
            gru = m;
            active = null;
            pat = null;
            NeuroGru.resetState();
            resetState();
            SALog.event("NEURO", "loaded GRU model=%s samples=%d loss=%.5f", m.name, m.samples, m.loss);
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    private static boolean loadPat(String base) {
        Path p = dir().resolve(safeName(base) + ".pat.json");
        try (Reader r = Files.newBufferedReader(p, StandardCharsets.UTF_8)) {
            NeuroPatterns.Model m = GSON.fromJson(r, NeuroPatterns.Model.class);
            if (m == null || m.n <= 0 || m.offYaw == null || m.offYaw.length < m.n) {
                return false;
            }
            pat = m;
            gru = null;
            active = null;
            NeuroPatterns.resetState();
            resetState();
            SALog.event("NEURO", "loaded PAT model=%s patterns=%d", m.name, m.n);
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    public static boolean load(String name) {
        boolean ok = loadRaw(name);
        if (ok) {
            RotationManager.neuralMode = true;
            Settings.save();
        }
        return ok;
    }

    /** Ключ активной модели для load(): name, name.gru или name.pat. */
    public static String activeKey() {
        if (pat != null) {
            return pat.name + ".pat";
        }
        if (gru != null) {
            return gru.name + ".gru";
        }
        return active == null ? null : active.name;
    }

    static boolean loadRaw(String name) {
        if (name.endsWith(".pat")) {
            return loadPat(name.substring(0, name.length() - 4));
        }
        if (name.endsWith(".gru")) {
            return loadGru(name.substring(0, name.length() - 4));
        }
        if (!Files.exists(dir().resolve(safeName(name) + ".json"))
                && Files.exists(dir().resolve(safeName(name) + ".gru.json"))) {
            return loadGru(name);
        }
        Path p = dir().resolve(safeName(name) + ".json");
        try (Reader r = Files.newBufferedReader(p, StandardCharsets.UTF_8)) {
            Model m = GSON.fromJson(r, Model.class);
            if (m == null || m.w1 == null || m.w1.length != H || m.w1[0].length != IN) {
                return false;
            }
            active = m;
            gru = null;
            pat = null;
            resetState();
            SALog.event("NEURO", "loaded model=%s samples=%d loss=%.5f", m.name, m.samples, m.loss);
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    public static boolean delete(String name) {
        try {
            if (name.endsWith(".pat")) {
                String b = name.substring(0, name.length() - 4);
                boolean ok = Files.deleteIfExists(dir().resolve(safeName(b) + ".pat.json"));
                if (ok && pat != null && safeName(b).equals(safeName(pat.name))) {
                    pat = null;
                }
                return ok;
            }
            if (name.endsWith(".gru")) {
                String b = name.substring(0, name.length() - 4);
                boolean ok = Files.deleteIfExists(dir().resolve(safeName(b) + ".gru.json"));
                if (ok && gru != null && safeName(b).equals(safeName(gru.name))) {
                    gru = null;
                }
                return ok;
            }
            boolean ok = Files.deleteIfExists(dir().resolve(safeName(name) + ".json"));
            if (ok && active != null && safeName(name).equals(safeName(active.name))) {
                active = null;
            }
            return ok;
        } catch (IOException e) {
            return false;
        }
    }

    private static void save(Model m) throws IOException {
        try (Writer w = Files.newBufferedWriter(dir().resolve(safeName(m.name) + ".json"), StandardCharsets.UTF_8)) {
            GSON.toJson(m, w);
        }
    }

    public static boolean hasModel() {
        return active != null || gru != null || pat != null;
    }

    public static String activeName() {
        if (pat != null) {
            return pat.name + " [PAT]";
        }
        if (gru != null) {
            return gru.name + " [GRU]";
        }
        return active == null ? null : active.name;
    }

    public static boolean isRecording() {
        return recording;
    }

    public static boolean isTraining() {
        return training;
    }

    public static int recordedSamples() {
        return recKind == 2 ? NeuroPatterns.recorded() : samples.size();
    }

    public static void resetState() {
        NeuroGru.resetState();
        NeuroPatterns.resetState();
        infState = false;
        java.util.Arrays.fill(infHist, 0f);
    }

    // ---------------------------------------------------------------- нейросеть

    private static double[] forward(Model m, double[] x, double[] h1, double[] h2) {
        for (int i = 0; i < H; i++) {
            double s = m.b1[i];
            for (int j = 0; j < IN; j++) {
                s += m.w1[i][j] * x[j];
            }
            h1[i] = Math.tanh(s);
        }
        for (int i = 0; i < H; i++) {
            double s = m.b2[i];
            for (int j = 0; j < H; j++) {
                s += m.w2[i][j] * h1[j];
            }
            h2[i] = Math.tanh(s);
        }
        double[] y = new double[OUT];
        for (int i = 0; i < OUT; i++) {
            double s = m.b3[i];
            for (int j = 0; j < H; j++) {
                s += m.w3[i][j] * h2[j];
            }
            y[i] = s;
        }
        return y;
    }

    private static Model initModel(String name, Random rng) {
        Model m = new Model();
        m.name = name;
        fill(m.w1, rng, Math.sqrt(1.0 / IN));
        fill(m.w2, rng, Math.sqrt(1.0 / H));
        fill(m.w3, rng, Math.sqrt(1.0 / H));
        return m;
    }

    private static void fill(double[][] w, Random rng, double scale) {
        for (double[] row : w) {
            for (int j = 0; j < row.length; j++) {
                row[j] = rng.nextGaussian() * scale;
            }
        }
    }

    /** Обучение мини-батчами SGD с моментом. Вызывается из фонового потока. */
    private static Model train(String name, List<float[]> data, List<Integer> slack, Model base) {
        Random rng = new Random(12345);
        Model m = initModel(name, rng);
        int n = data.size();
        int batch = 64;
        int epochs = 60;
        double lr = 0.02;
        if (base != null && base.w1.length == H && base.w1[0].length == IN) {
            // дообучение: стартуем с весов прошлой модели, мягкий learning rate
            m.w1 = copy(base.w1);
            m.b1 = base.b1.clone();
            m.w2 = copy(base.w2);
            m.b2 = base.b2.clone();
            m.w3 = copy(base.w3);
            m.b3 = base.b3.clone();
            epochs = 30;
            lr = 0.006;
        }
        double mom = 0.9;

        double[][] vw1 = new double[H][IN];
        double[] vb1 = new double[H];
        double[][] vw2 = new double[H][H];
        double[] vb2 = new double[H];
        double[][] vw3 = new double[OUT][H];
        double[] vb3 = new double[OUT];

        int[] order = new int[n];
        for (int i = 0; i < n; i++) {
            order[i] = i;
        }
        double[] h1 = new double[H];
        double[] h2 = new double[H];
        double lastLoss = 0;

        for (int ep = 0; ep < epochs; ep++) {
            for (int i = n - 1; i > 0; i--) {
                int j = rng.nextInt(i + 1);
                int t = order[i];
                order[i] = order[j];
                order[j] = t;
            }
            double epochLoss = 0;
            double curLr = lr * (1.0 - 0.9 * ep / epochs);
            for (int start = 0; start < n; start += batch) {
                int end = Math.min(n, start + batch);
                double[][] g1 = new double[H][IN];
                double[] gb1 = new double[H];
                double[][] g2 = new double[H][H];
                double[] gb2 = new double[H];
                double[][] g3 = new double[OUT][H];
                double[] gb3 = new double[OUT];
                for (int k = start; k < end; k++) {
                    float[] s = data.get(order[k]);
                    double[] x = new double[IN];
                    for (int j = 0; j < IN; j++) {
                        x[j] = s[j];
                    }
                    double[] y = forward(m, x, h1, h2);
                    double[] dy = new double[OUT];
                    for (int o = 0; o < OUT; o++) {
                        dy[o] = y[o] - s[IN + o];
                        epochLoss += dy[o] * dy[o];
                    }
                    double[] dh2 = new double[H];
                    for (int o = 0; o < OUT; o++) {
                        gb3[o] += dy[o];
                        for (int j = 0; j < H; j++) {
                            g3[o][j] += dy[o] * h2[j];
                            dh2[j] += m.w3[o][j] * dy[o];
                        }
                    }
                    double[] dh1 = new double[H];
                    for (int i = 0; i < H; i++) {
                        double d = dh2[i] * (1 - h2[i] * h2[i]);
                        gb2[i] += d;
                        for (int j = 0; j < H; j++) {
                            g2[i][j] += d * h1[j];
                            dh1[j] += m.w2[i][j] * d;
                        }
                    }
                    for (int i = 0; i < H; i++) {
                        double d = dh1[i] * (1 - h1[i] * h1[i]);
                        gb1[i] += d;
                        for (int j = 0; j < IN; j++) {
                            g1[i][j] += d * x[j];
                        }
                    }
                }
                double inv = 1.0 / (end - start);
                for (int i = 0; i < H; i++) {
                    for (int j = 0; j < IN; j++) {
                        vw1[i][j] = mom * vw1[i][j] - curLr * g1[i][j] * inv;
                        m.w1[i][j] += vw1[i][j];
                    }
                    vb1[i] = mom * vb1[i] - curLr * gb1[i] * inv;
                    m.b1[i] += vb1[i];
                    for (int j = 0; j < H; j++) {
                        vw2[i][j] = mom * vw2[i][j] - curLr * g2[i][j] * inv;
                        m.w2[i][j] += vw2[i][j];
                    }
                    vb2[i] = mom * vb2[i] - curLr * gb2[i] * inv;
                    m.b2[i] += vb2[i];
                }
                for (int o = 0; o < OUT; o++) {
                    for (int j = 0; j < H; j++) {
                        vw3[o][j] = mom * vw3[o][j] - curLr * g3[o][j] * inv;
                        m.w3[o][j] += vw3[o][j];
                    }
                    vb3[o] = mom * vb3[o] - curLr * gb3[o] * inv;
                    m.b3[o] += vb3[o];
                }
            }
            lastLoss = epochLoss / (n * (double) OUT);
        }
        m.samples = n + (base != null ? base.samples : 0);
        m.loss = lastLoss;
        List<Integer> allSlack = new ArrayList<>(slack);
        if (base != null && base.attackSlack != null) {
            for (int v : base.attackSlack) {
                allSlack.add(v);
            }
        }
        m.attackSlack = new int[allSlack.size()];
        for (int i = 0; i < allSlack.size(); i++) {
            m.attackSlack[i] = allSlack.get(i);
        }
        m.sessions = (base != null ? base.sessions : 0) + 1;
        profile(m, data);
        return m;
    }

    private static double[][] copy(double[][] a) {
        double[][] r = new double[a.length][];
        for (int i = 0; i < a.length; i++) {
            r[i] = a[i].clone();
        }
        return r;
    }

    /** {скорость p95, ускорение p95, доля смен направления} по записи. */
    static double[] profileStats(List<float[]> data) {
        Model tmp = new Model();
        profile(tmp, data);
        if (tmp.speedP95 <= 0) {
            return null;
        }
        return new double[]{tmp.speedP95, tmp.accelP95, tmp.dirChangeRate};
    }

    /** Профиль движений: перцентили скорости и ускорения и доля смен направления (по последовательным сэмплам). */
    private static void profile(Model m, List<float[]> data) {
        int n = data.size();
        if (n < 10) {
            return;
        }
        double[] speed = new double[n];
        double[] acc = new double[n];
        int changes = 0;
        for (int i = 0; i < n; i++) {
            float[] s = data.get(i);
            speed[i] = Math.hypot(s[IN] * 20.0, s[IN + 1] * 20.0);
            if (i > 0) {
                float[] q = data.get(i - 1);
                acc[i] = Math.hypot((s[IN] - q[IN]) * 20.0, (s[IN + 1] - q[IN + 1]) * 20.0);
                if (s[IN] * q[IN] < 0 && Math.abs(s[IN]) > 0.01 && Math.abs(q[IN]) > 0.01) {
                    changes++;
                }
            }
        }
        double[] sp = speed.clone();
        double[] ac = acc.clone();
        java.util.Arrays.sort(sp);
        java.util.Arrays.sort(ac);
        int k = (int) Math.min(n - 1, Math.floor(n * 0.95));
        double newSpeed = sp[k];
        double newAcc = ac[k];
        double newRate = changes / (double) n;
        // при дообучении сглаживаем со старым профилем
        if (m.speedP95 > 0) {
            newSpeed = 0.5 * (newSpeed + m.speedP95);
            newAcc = 0.5 * (newAcc + m.accelP95);
            newRate = 0.5 * (newRate + m.dirChangeRate);
        }
        m.speedP95 = newSpeed;
        m.accelP95 = newAcc;
        m.dirChangeRate = newRate;
    }

    // ---------------------------------------------------------------- инференс

    private static double[] features(float errYaw, float errPitch, float dist, float dErrYaw, float dErrPitch,
                                     float[] h, boolean onGround, boolean ready, float sinceAttack) {
        float pDYaw = h[0];
        float pDPitch = h[1];
        return new double[]{
                Mth.clamp(errYaw / 45.0f, -2f, 2f),
                Mth.clamp(errPitch / 45.0f, -2f, 2f),
                Mth.clamp(dist / 6.0f, 0f, 1.5f),
                Mth.clamp(dErrYaw / 10.0f, -2f, 2f),
                Mth.clamp(dErrPitch / 10.0f, -2f, 2f),
                Mth.clamp(pDYaw / 20.0f, -1f, 1f),
                Mth.clamp(pDPitch / 20.0f, -1f, 1f),
                onGround ? 1.0 : 0.0,
                ready ? 1.0 : 0.0,
                Mth.clamp(sinceAttack / 20.0f, 0f, 1f),
                // окно истории: поворот 2 и 3 тика назад (последовательность движений)
                Mth.clamp(h[2] / 20.0f, -1f, 1f),
                Mth.clamp(h[3] / 20.0f, -1f, 1f),
                Mth.clamp(h[4] / 20.0f, -1f, 1f),
                Mth.clamp(h[5] / 20.0f, -1f, 1f)
        };
    }

    /**
     * Один шаг наведения по модели. Возвращает новые {yaw, pitch} сервера или null, если модели нет.
     * Результат квантуется в отсчёты мыши и ограничивается по скорости; если модель тянет в сторону от цели,
     * используется страховочный доворот.
     */
    public static float[] step(Minecraft client, float curYaw, float curPitch, float aimYaw, float aimPitch,
                               float dist, float maxDegPerTick) {
        Model m = active;
        NeuroGru.Model g = gru;
        NeuroPatterns.Model pm = pat;
        if (pm != null && client.player != null) {
            Player tg = RotationManager.getTarget();
            float spd = tg == null ? 0.0f
                    : (float) Math.hypot(tg.getX() - tg.xo, tg.getZ() - tg.zo);
            float[] off = NeuroPatterns.offset(pm, dist, spd, !client.player.onGround(), 2.5f, 2.0f);
            // оффсет задаёт, на сколько камера игрока обычно смещена от идеальной точки
            return RotationManager.classicStep(client, curYaw, curPitch,
                    aimYaw + off[0], Mth.clamp(aimPitch + off[1], -90.0f, 90.0f));
        }
        if ((m == null && g == null) || client.player == null) {
            return null;
        }
        LocalPlayer p = client.player;
        float errYaw = Mth.wrapDegrees(aimYaw - curYaw);
        float errPitch = aimPitch - curPitch;
        if (!infState) {
            prevErrYaw = errYaw;
            prevErrPitch = errPitch;
            infState = true;
        }
        double[] x = features(errYaw, errPitch, dist, errYaw - prevErrYaw, errPitch - prevErrPitch,
                infHist, p.onGround(), p.getAttackStrengthScale(0.0f) >= 0.9f,
                recTicksSinceAttack);
        float dYaw;
        float dPitch;
        double profSpeed;
        double profAccel;
        if (g != null) {
            // GRU: выборка из предсказанного распределения (не среднее), как у живого движения
            double[] o = NeuroGru.infer(g, java.util.Arrays.copyOf(x, NeuroGru.IN));
            ThreadLocalRandom rr = ThreadLocalRandom.current();
            double sy = Mth.clamp(rr.nextGaussian(), -2.5, 2.5);
            double sp = Mth.clamp(rr.nextGaussian(), -2.5, 2.5);
            // шум выборки уменьшен (плавность), затем сглаживание с прошлым тиком и подтяжка к цели
            dYaw = (float) Mth.clamp(o[0] + o[2] * sy * 0.35, -1.0, 1.0) * 20.0f;
            dPitch = (float) Mth.clamp(o[1] + o[3] * sp * 0.35, -1.0, 1.0) * 20.0f;
            dYaw = dYaw * 0.55f + infHist[0] * 0.20f + errYaw * 0.25f * 0.30f;
            dPitch = dPitch * 0.55f + infHist[1] * 0.20f + errPitch * 0.25f * 0.30f;
            profSpeed = g.speedP95;
            profAccel = g.accelP95;
        } else {
            double[] y = forward(m, x, new double[H], new double[H]);
            dYaw = (float) Mth.clamp(y[0], -1.0, 1.0) * 20.0f;
            dPitch = (float) Mth.clamp(y[1], -1.0, 1.0) * 20.0f;
            profSpeed = m.speedP95;
            profAccel = m.accelP95;
        }

        // страховка: не уходить от цели и не перелетать её дальше чем на 1 градус
        dYaw = guard(dYaw, errYaw);
        dPitch = guard(dPitch, errPitch);

        // профиль игрока: не быстрее и не резче, чем он сам двигается
        float speedCap = maxDegPerTick;
        if (profSpeed > 1.0) {
            speedCap = Math.min(speedCap, (float) (profSpeed * 1.15));
        }
        if (profAccel > 0.5) {
            float lim = (float) (profAccel * 1.2);
            dYaw = Mth.clamp(dYaw, infHist[0] - lim, infHist[0] + lim);
            dPitch = Mth.clamp(dPitch, infHist[1] - lim, infHist[1] + lim);
        }
        float mag = (float) Math.hypot(dYaw, dPitch);
        maxDegPerTick = speedCap;
        if (mag > maxDegPerTick) {
            float k = maxDegPerTick / mag;
            dYaw *= k;
            dPitch *= k;
        }

        float gcd = RotationManager.getMouseGcd(client);
        long cy = Math.round(dYaw / gcd);
        long cp = Math.round(dPitch / gcd);
        float outYaw = curYaw + cy * gcd;
        float outPitch = Mth.clamp(curPitch + cp * gcd, -90.0f, 90.0f);

        for (int i = 5; i >= 2; i--) {
            infHist[i] = infHist[i - 2];
        }
        infHist[0] = cy * gcd;
        infHist[1] = cp * gcd;
        prevErrYaw = errYaw;
        prevErrPitch = errPitch;
        return new float[]{outYaw, outPitch};
    }

    private static float guard(float d, float err) {
        if (Math.abs(err) > 1.5f && Math.signum(d) != Math.signum(err)) {
            return err * 0.25f;
        }
        float lim = Math.abs(err) + 1.0f;
        return Mth.clamp(d, -lim, lim);
    }

    /** Задержка удара (в тиках) из распределения, записанного у игрока. 0 если данных нет. */
    public static int sampleAttackSlack() {
        int[] sl = pat != null ? pat.attackSlack
                : (gru != null ? gru.attackSlack : (active != null ? active.attackSlack : null));
        if (sl == null || sl.length == 0) {
            return 0;
        }
        return Mth.clamp(sl[ThreadLocalRandom.current().nextInt(sl.length)], 0, 4);
    }

    // ---------------------------------------------------------------- запись

    public static String startRecording(String name) {
        return startRecording(name, false);
    }

    public static String startRecording(String name, boolean gruMode) {
        return startRecording(name, gruMode ? 1 : 0);
    }

    public static String startRecording(String name, int kind) {
        boolean gruMode = kind == 1;
        if (training) {
            return "Идёт обучение, подожди.";
        }
        if (recording) {
            return "Запись уже идёт: /train stop";
        }
        recKind = kind;
        NeuroPatterns.clearRecording();
        recName = safeName(name);
        recGru = gruMode;
        recBase = null;
        recGruBase = null;
        episodeStarts.clear();
        newEpisode = true;
        if (gruMode) {
            Path ge = dir().resolve(recName + ".gru.json");
            if (Files.exists(ge)) {
                try (Reader r = Files.newBufferedReader(ge, StandardCharsets.UTF_8)) {
                    NeuroGru.Model b = GSON.fromJson(r, NeuroGru.Model.class);
                    if (b != null && b.p != null && b.p.length == NeuroGru.NP) {
                        recGruBase = b;
                    }
                } catch (Exception ignored) {
                }
            }
        }
        Path existing = dir().resolve(recName + ".json");
        if (Files.exists(existing)) {
            try (Reader r = Files.newBufferedReader(existing, StandardCharsets.UTF_8)) {
                Model b = GSON.fromJson(r, Model.class);
                if (b != null && b.w1 != null && b.w1.length == H && b.w1[0].length == IN) {
                    recBase = b;
                }
            } catch (Exception ignored) {
            }
        }
        samples.clear();
        slackSamples.clear();
        recHasPrev = false;
        recReadyTicks = 0;
        recording = true;
        SALog.event("NEURO", "recording started name=%s", recName);
        return null;
    }

    /** Остановить запись и запустить обучение в фоне. */
    public static String stopAndTrain(Minecraft client) {
        if (!recording) {
            return "Запись не идёт.";
        }
        recording = false;
        if (recKind == 2) {
            if (NeuroPatterns.recorded() < 300) {
                int n = NeuroPatterns.recorded();
                NeuroPatterns.clearRecording();
                return "Мало данных: " + n + " < 300. Подерись с игроками подольше.";
            }
            NeuroPatterns.Model pb = null;
            Path ex = dir().resolve(recName + ".pat.json");
            if (Files.exists(ex)) {
                try (Reader r = Files.newBufferedReader(ex, StandardCharsets.UTF_8)) {
                    pb = GSON.fromJson(r, NeuroPatterns.Model.class);
                } catch (Exception ignored) {
                }
            }
            NeuroPatterns.Model pm = NeuroPatterns.build(recName, new ArrayList<>(slackSamples), pb);
            try (Writer w = Files.newBufferedWriter(dir().resolve(recName + ".pat.json"), StandardCharsets.UTF_8)) {
                GSON.toJson(pm, w);
            } catch (IOException e) {
                return "Не удалось сохранить: " + e;
            }
            pat = pm;
            gru = null;
            active = null;
            resetState();
            SALog.event("NEURO", "saved PAT name=%s patterns=%d", recName, pm.n);
            return "OK:Паттерны " + recName + " сохранены: " + pm.n + ", сессий " + pm.sessions;
        }
        if (samples.size() < (recGru ? 1500 : MIN_SAMPLES)) {
            int n = samples.size();
            samples.clear();
            return "Мало данных: " + n + " < " + (recGru ? 1500 : MIN_SAMPLES) + ". Подерись с игроками подольше.";
        }
        final List<float[]> data = new ArrayList<>(samples);
        final List<Integer> slack = new ArrayList<>(slackSamples);
        final String name = recName;
        final Model base = recBase;
        final boolean gruTrain = recGru;
        final NeuroGru.Model gBase = recGruBase;
        final List<Integer> eps = new ArrayList<>(episodeStarts);
        samples.clear();
        training = true;
        Thread t = new Thread(() -> {
            String msg;
            try {
                if (gruTrain) {
                    NeuroGru.Model gm = NeuroGru.train(name, data, eps, slack, gBase);
                    try (Writer w = Files.newBufferedWriter(
                            dir().resolve(safeName(name) + ".gru.json"), StandardCharsets.UTF_8)) {
                        GSON.toJson(gm, w);
                    }
                    gru = gm;
                    active = null;
                    NeuroGru.resetState();
                    resetState();
                    msg = "§aGRU " + name + (gBase != null ? " дообучена" : " обучена") + ": " + gm.samples
                            + " сэмплов, сессий " + gm.sessions + ", NLL " + String.format("%.4f", gm.loss)
                            + String.format(" | скорость p95 %.1f°, ускорение p95 %.1f°", gm.speedP95, gm.accelP95);
                    SALog.event("NEURO", "trained GRU name=%s samples=%d nll=%.5f", name, gm.samples, gm.loss);
                } else {
                    Model m = train(name, data, slack, base);
                    save(m);
                    active = m;
                    gru = null;
                    resetState();
                    msg = "§aМодель " + name + (base != null ? " дообучена" : " обучена") + ": " + m.samples
                            + " сэмплов, сессий " + m.sessions + ", ошибка " + String.format("%.4f", m.loss)
                            + String.format(" | скорость p95 %.1f°, ускорение p95 %.1f°", m.speedP95, m.accelP95);
                    SALog.event("NEURO", "trained name=%s samples=%d loss=%.5f slack=%d", name, m.samples, m.loss, slack.size());
                }
            } catch (Exception e) {
                msg = "§cОбучение не удалось: " + e;
            }
            if (msg.startsWith("§a")) {
                RotationManager.neuralMode = true;
                Settings.save();
            }
            training = false;
            final String out = msg;
            client.execute(() -> {
                if (client.player != null) {
                    client.player.displayClientMessage(net.minecraft.network.chat.Component.literal(out), false);
                }
            });
        }, "silentaura-neuro-train");
        t.setDaemon(true);
        t.start();
        return null;
    }

    /** Вызывается в начале клиентского тика. */
    public static void onStartTick(Minecraft client) {
        if (!recording || client.player == null || client.level == null) {
            return;
        }
        LocalPlayer p = client.player;
        float camYaw = p.getYRot();
        float camPitch = p.getXRot();

        // тайминг удара: тики между готовностью кулдауна и ударом
        float scale = p.getAttackStrengthScale(0.0f);
        if (scale >= 1.0f) {
            recReadyTicks++;
        }
        if (recPrevScale >= 0.9f && scale < 0.2f) {
            slackSamples.add(Math.min(recReadyTicks, 6));
            recReadyTicks = 0;
            recTicksSinceAttack = 0;
        } else if (recTicksSinceAttack < 40) {
            recTicksSinceAttack++;
        }
        if (scale < 1.0f) {
            recReadyTicks = 0;
        }
        recPrevScale = scale;

        Player target = nearest(client, 6.0);
        if (target == null) {
            recHasPrev = false;
            newEpisode = true;
            return;
        }
        Vec3 eye = p.getEyePosition();
        Vec3 aim = target.position().add(0, target.getBbHeight() * 0.65, 0);
        double dx = aim.x - eye.x;
        double dy = aim.y - eye.y;
        double dz = aim.z - eye.z;
        float aimYaw = (float) Math.toDegrees(Math.atan2(-dx, dz));
        float aimPitch = (float) -Math.toDegrees(Math.atan2(dy, Math.hypot(dx, dz)));
        float dist = (float) eye.distanceTo(aim);

        if (recKind == 2) {
            float spd = (float) Math.hypot(target.getX() - target.xo, target.getZ() - target.zo);
            NeuroPatterns.capture(Mth.wrapDegrees(camYaw - aimYaw), camPitch - aimPitch, dist, spd, !p.onGround());
            recHasPrev = true;
            return;
        }

        if (recHasPrev) {
            float dYaw = camYaw - recPrevCamYaw;
            float dPitch = camPitch - recPrevCamPitch;
            if (Math.abs(dYaw) < 60.0f && Math.abs(dPitch) < 60.0f) {
                float errYaw = Mth.wrapDegrees(aimYaw - recPrevCamYaw);
                float errPitch = aimPitch - recPrevCamPitch;
                if (Math.abs(errYaw) < 90.0f && samples.size() < MAX_SAMPLES) {
                    double[] f = features(errYaw, errPitch, dist, errYaw - recPrevErrYaw, errPitch - recPrevErrPitch,
                            recHist, p.onGround(), scale >= 0.9f, recTicksSinceAttack);
                    if (newEpisode) {
                        episodeStarts.add(samples.size());
                        newEpisode = false;
                    }
                    float[] s = new float[IN + OUT];
                    for (int i = 0; i < IN; i++) {
                        s[i] = (float) f[i];
                    }
                    s[IN] = Mth.clamp(dYaw / 20.0f, -1f, 1f);
                    s[IN + 1] = Mth.clamp(dPitch / 20.0f, -1f, 1f);
                    samples.add(s);
                }
                recPrevErrYaw = errYaw;
                recPrevErrPitch = errPitch;
            }
            for (int i = 5; i >= 2; i--) {
                recHist[i] = recHist[i - 2];
            }
            recHist[0] = dYaw;
            recHist[1] = dPitch;
        } else {
            recPrevErrYaw = Mth.wrapDegrees(aimYaw - camYaw);
            recPrevErrPitch = aimPitch - camPitch;
            java.util.Arrays.fill(recHist, 0f);
        }
        recPrevCamYaw = camYaw;
        recPrevCamPitch = camPitch;
        recHasPrev = true;

        if (samples.size() >= MAX_SAMPLES && recording) {
            stopAndTrain(client);
        }
    }

    private static Player nearest(Minecraft client, double range) {
        Player best = null;
        double bestD = range * range;
        for (Player o : client.level.players()) {
            if (o == client.player || o.isSpectator() || !o.isAlive()) {
                continue;
            }
            double d = o.distanceToSqr(client.player);
            if (d < bestD) {
                bestD = d;
                best = o;
            }
        }
        return best;
    }
}
