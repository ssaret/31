package com.silentaura.client;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ThreadLocalRandom;

/**
 * Третья нейро-модель (neu3): память паттернов прицеливания.
 * Пока игрок целится сам, записывается, насколько его камера смещена от идеальной точки (оффсет)
 * в зависимости от контекста: дистанция, скорость цели, в воздухе ли игрок, давно ли был удар.
 * При работе из записи выбираются несколько самых похожих ситуаций и из них случайно берётся один оффсет
 * (не среднее: усреднение делает ротацию слишком плавной). Оффсет ограничен, чтобы удары попадали.
 */
public final class NeuroPatterns {
    public static final class Model {
        public String name;
        public int n;
        public float[] offYaw = new float[0];
        public float[] offPitch = new float[0];
        public float[] dist = new float[0];
        public float[] speed = new float[0];
        public float[] air = new float[0];
        public int[] attackSlack = new int[0];
        public int sessions = 1;
    }

    // буфер записи
    private static final List<float[]> rec = new ArrayList<>();
    private static final int MAX = 20000;

    // состояние инференса
    private static float curYaw, curPitch;
    private static int holdLeft = 0;

    private NeuroPatterns() {}

    public static void clearRecording() {
        rec.clear();
    }

    public static int recorded() {
        return rec.size();
    }

    /** offset = камера минус идеальная точка; записываем, только если игрок реально на цели (в пределах 12°). */
    public static void capture(float offYaw, float offPitch, float dist, float speed, boolean air) {
        if (Math.abs(offYaw) > 12.0f || Math.abs(offPitch) > 12.0f || rec.size() >= MAX) {
            return;
        }
        rec.add(new float[]{offYaw, offPitch, dist, speed, air ? 1.0f : 0.0f});
    }

    public static Model build(String name, List<Integer> slack, Model base) {
        int add = rec.size();
        int baseN = base != null ? base.n : 0;
        int total = Math.min(MAX, add + baseN);
        Model m = new Model();
        m.name = name;
        m.n = total;
        m.offYaw = new float[total];
        m.offPitch = new float[total];
        m.dist = new float[total];
        m.speed = new float[total];
        m.air = new float[total];
        int k = 0;
        if (base != null) {
            // при дообучении старые паттерны остаются, новые добавляются
            int keep = Math.min(baseN, total - Math.min(add, total));
            for (int i = baseN - keep; i < baseN; i++, k++) {
                m.offYaw[k] = base.offYaw[i];
                m.offPitch[k] = base.offPitch[i];
                m.dist[k] = base.dist[i];
                m.speed[k] = base.speed[i];
                m.air[k] = base.air[i];
            }
        }
        for (int i = 0; i < add && k < total; i++, k++) {
            float[] r = rec.get(i);
            m.offYaw[k] = r[0];
            m.offPitch[k] = r[1];
            m.dist[k] = r[2];
            m.speed[k] = r[3];
            m.air[k] = r[4];
        }
        List<Integer> all = new ArrayList<>(slack);
        if (base != null && base.attackSlack != null) {
            for (int v : base.attackSlack) {
                all.add(v);
            }
        }
        m.attackSlack = new int[all.size()];
        for (int i = 0; i < all.size(); i++) {
            m.attackSlack[i] = all.get(i);
        }
        m.sessions = (base != null ? base.sessions : 0) + 1;
        rec.clear();
        return m;
    }

    public static void resetState() {
        curYaw = 0;
        curPitch = 0;
        holdLeft = 0;
    }

    /**
     * Текущий оффсет {yaw, pitch} для контекста. Раз в 2-4 тика выбирается новая цель оффсета из похожих
     * записей, между выборками оффсет плавно подтягивается к ней.
     */
    private static float tgtYaw, tgtPitch;

    public static float[] offset(Model m, float dist, float speed, boolean air, float maxYaw, float maxPitch) {
        ThreadLocalRandom rng = ThreadLocalRandom.current();
        if (holdLeft <= 0 && m.n > 0) {
            int kNear = 16;
            int[] idx = new int[kNear];
            float[] score = new float[kNear];
            int found = 0;
            for (int i = 0; i < m.n; i++) {
                float d = Math.abs(m.dist[i] - dist) / 1.5f
                        + Math.abs(m.speed[i] - speed) / 0.1f
                        + (m.air[i] > 0.5f != air ? 1.5f : 0.0f);
                if (found < kNear) {
                    idx[found] = i;
                    score[found] = d;
                    found++;
                } else {
                    int worst = 0;
                    for (int j = 1; j < kNear; j++) {
                        if (score[j] > score[worst]) {
                            worst = j;
                        }
                    }
                    if (d < score[worst]) {
                        idx[worst] = i;
                        score[worst] = d;
                    }
                }
            }
            if (found > 0) {
                float total = 0;
                float[] w = new float[found];
                for (int j = 0; j < found; j++) {
                    w[j] = 1.0f / (0.3f + score[j]);
                    total += w[j];
                }
                float pick = rng.nextFloat() * total;
                int chosen = idx[0];
                for (int j = 0; j < found; j++) {
                    pick -= w[j];
                    if (pick <= 0) {
                        chosen = idx[j];
                        break;
                    }
                }
                tgtYaw = m.offYaw[chosen];
                tgtPitch = m.offPitch[chosen];
            }
            holdLeft = 2 + rng.nextInt(3);
        }
        holdLeft--;
        curYaw += (tgtYaw - curYaw) * 0.5f;
        curPitch += (tgtPitch - curPitch) * 0.5f;
        return new float[]{
                Math.max(-maxYaw, Math.min(maxYaw, curYaw)),
                Math.max(-maxPitch, Math.min(maxPitch, curPitch))
        };
    }
}
