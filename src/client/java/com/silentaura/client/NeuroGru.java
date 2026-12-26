package com.silentaura.client;

import java.util.ArrayList;
import java.util.List;
import java.util.Random;

/**
 * Вторая нейро-модель: GRU (рекуррентная сеть) с гауссовым выходом и лоссом NLL.
 * Сеть предсказывает не одно число, а распределение (среднее и разброс) поворота на тик,
 * поэтому движение получается не усреднённым, а с естественной вариативностью, как у игрока.
 * Весь код на чистой Java (BPTT + Adam).
 */
public final class NeuroGru {
    public static final int IN = 10;
    public static final int H = 24;
    public static final int OUT = 4; // mu_yaw, mu_pitch, logsigma_yaw, logsigma_pitch
    private static final int T = 24;

    private static final int OWZ = 0;
    private static final int OUZ = OWZ + H * IN;
    private static final int OBZ = OUZ + H * H;
    private static final int OWR = OBZ + H;
    private static final int OUR = OWR + H * IN;
    private static final int OBR = OUR + H * H;
    private static final int OWN = OBR + H;
    private static final int OUN = OWN + H * IN;
    private static final int OBN = OUN + H * H;
    private static final int OWO = OBN + H;
    private static final int OBO = OWO + OUT * H;
    public static final int NP = OBO + OUT;

    public static final class Model {
        public String name;
        public int samples;
        public double loss;
        public double[] p = new double[NP];
        public int[] attackSlack = new int[0];
        public double speedP95;
        public double accelP95;
        public double dirChangeRate;
        public int sessions = 1;
    }

    // состояние инференса
    private static final double[] h = new double[H];

    private NeuroGru() {}

    public static void resetState() {
        java.util.Arrays.fill(h, 0.0);
    }

    private static double sigmoid(double v) {
        return 1.0 / (1.0 + Math.exp(-v));
    }

    /** Один шаг GRU. Пишет новое скрытое состояние в hOut и промежуточные значения (для BPTT). */
    private static void cell(double[] p, double[] x, double[] hp, double[] hOut,
                             double[] z, double[] r, double[] n, double[] un) {
        for (int i = 0; i < H; i++) {
            double az = p[OBZ + i];
            double ar = p[OBR + i];
            double u = 0;
            for (int j = 0; j < IN; j++) {
                az += p[OWZ + i * IN + j] * x[j];
                ar += p[OWR + i * IN + j] * x[j];
            }
            for (int k = 0; k < H; k++) {
                az += p[OUZ + i * H + k] * hp[k];
                ar += p[OUR + i * H + k] * hp[k];
                u += p[OUN + i * H + k] * hp[k];
            }
            z[i] = sigmoid(az);
            r[i] = sigmoid(ar);
            un[i] = u;
            double an = p[OBN + i] + r[i] * u;
            for (int j = 0; j < IN; j++) {
                an += p[OWN + i * IN + j] * x[j];
            }
            n[i] = Math.tanh(an);
            hOut[i] = (1.0 - z[i]) * n[i] + z[i] * hp[i];
        }
    }

    private static void head(double[] p, double[] hh, double[] y) {
        for (int o = 0; o < OUT; o++) {
            double s = p[OBO + o];
            for (int i = 0; i < H; i++) {
                s += p[OWO + o * H + i] * hh[i];
            }
            y[o] = s;
        }
    }

    /** Инференс на один тик. Возвращает {muYaw, muPitch, sigmaYaw, sigmaPitch} (в единицах дельта/20). */
    public static double[] infer(Model m, double[] x) {
        double[] hn = new double[H];
        double[] z = new double[H];
        double[] r = new double[H];
        double[] n = new double[H];
        double[] un = new double[H];
        cell(m.p, x, h, hn, z, r, n, un);
        System.arraycopy(hn, 0, h, 0, H);
        double[] y = new double[OUT];
        head(m.p, h, y);
        double sy = Math.exp(Math.max(-5.0, Math.min(1.0, y[2])));
        double sp = Math.exp(Math.max(-5.0, Math.min(1.0, y[3])));
        return new double[]{y[0], y[1], sy, sp};
    }

    private static Model init(String name, Random rng) {
        Model m = new Model();
        m.name = name;
        double sIn = Math.sqrt(1.0 / IN);
        double sH = Math.sqrt(1.0 / H);
        for (int i = 0; i < H * IN; i++) {
            m.p[OWZ + i] = rng.nextGaussian() * sIn;
            m.p[OWR + i] = rng.nextGaussian() * sIn;
            m.p[OWN + i] = rng.nextGaussian() * sIn;
        }
        for (int i = 0; i < H * H; i++) {
            m.p[OUZ + i] = rng.nextGaussian() * sH;
            m.p[OUR + i] = rng.nextGaussian() * sH;
            m.p[OUN + i] = rng.nextGaussian() * sH;
        }
        for (int i = 0; i < OUT * H; i++) {
            m.p[OWO + i] = rng.nextGaussian() * sH * 0.5;
        }
        m.p[OBO + 2] = -2.0;
        m.p[OBO + 3] = -2.0;
        return m;
    }

    /** Окна последовательностей по эпизодам (непрерывным отрезкам записи). */
    private static List<int[]> windows(int n, List<Integer> episodeStarts) {
        List<int[]> w = new ArrayList<>();
        for (int e = 0; e < episodeStarts.size(); e++) {
            int s = episodeStarts.get(e);
            int end = e + 1 < episodeStarts.size() ? episodeStarts.get(e + 1) : n;
            if (end - s < 8) {
                continue;
            }
            for (int a = s; a < end; a += T / 2) {
                int len = Math.min(T, end - a);
                if (len < 8) {
                    break;
                }
                w.add(new int[]{a, len});
            }
        }
        return w;
    }

    public static Model train(String name, List<float[]> data, List<Integer> episodeStarts,
                              List<Integer> slack, Model base) {
        Random rng = new Random(777);
        Model m = init(name, rng);
        int epochs = 25;
        double lr = 0.004;
        if (base != null && base.p != null && base.p.length == NP) {
            System.arraycopy(base.p, 0, m.p, 0, NP);
            epochs = 12;
            lr = 0.0012;
        }
        List<int[]> wins = windows(data.size(), episodeStarts);
        if (wins.isEmpty()) {
            // нет непрерывных эпизодов: режем всю запись подряд
            List<Integer> one = new ArrayList<>();
            one.add(0);
            wins = windows(data.size(), one);
        }
        int batch = 16;
        double[] mA = new double[NP];
        double[] vA = new double[NP];
        long step = 0;
        double last = 0;

        double[][] hs = new double[T + 1][H];
        double[][] zs = new double[T][H];
        double[][] rs = new double[T][H];
        double[][] ns = new double[T][H];
        double[][] uns = new double[T][H];
        double[][] xs = new double[T][IN];
        double[][] ys = new double[T][OUT];

        for (int ep = 0; ep < epochs; ep++) {
            java.util.Collections.shuffle(wins, rng);
            double epLoss = 0;
            int epCount = 0;
            for (int b0 = 0; b0 < wins.size(); b0 += batch) {
                int b1 = Math.min(wins.size(), b0 + batch);
                double[] g = new double[NP];
                int steps = 0;
                for (int wi = b0; wi < b1; wi++) {
                    int[] w = wins.get(wi);
                    int len = w[1];
                    java.util.Arrays.fill(hs[0], 0.0);
                    for (int t = 0; t < len; t++) {
                        float[] s = data.get(w[0] + t);
                        for (int j = 0; j < IN; j++) {
                            xs[t][j] = s[j];
                        }
                        cell(m.p, xs[t], hs[t], hs[t + 1], zs[t], rs[t], ns[t], uns[t]);
                        head(m.p, hs[t + 1], ys[t]);
                    }
                    double[] dhNext = new double[H];
                    for (int t = len - 1; t >= 0; t--) {
                        float[] s = data.get(w[0] + t);
                        double[] dy = new double[OUT];
                        for (int d = 0; d < 2; d++) {
                            double tgt = s[IN + d];
                            double mu = ys[t][d];
                            double ls = Math.max(-5.0, Math.min(1.0, ys[t][2 + d]));
                            double inv = Math.exp(-2.0 * ls);
                            double diff = tgt - mu;
                            epLoss += ls + 0.5 * diff * diff * inv;
                            dy[d] = clip(-diff * inv, 5.0);
                            boolean inside = ys[t][2 + d] > -5.0 && ys[t][2 + d] < 1.0;
                            dy[2 + d] = inside ? clip(1.0 - diff * diff * inv, 5.0) : 0.0;
                        }
                        epCount++;
                        steps++;
                        double[] dh = new double[H];
                        for (int o = 0; o < OUT; o++) {
                            g[OBO + o] += dy[o];
                            for (int i = 0; i < H; i++) {
                                g[OWO + o * H + i] += dy[o] * hs[t + 1][i];
                                dh[i] += m.p[OWO + o * H + i] * dy[o];
                            }
                        }
                        for (int i = 0; i < H; i++) {
                            dh[i] += dhNext[i];
                        }
                        double[] dhPrev = new double[H];
                        for (int i = 0; i < H; i++) {
                            double z = zs[t][i];
                            double r = rs[t][i];
                            double n = ns[t][i];
                            double dn = dh[i] * (1.0 - z);
                            double dz = dh[i] * (hs[t][i] - n);
                            dhPrev[i] += dh[i] * z;
                            double dnPre = dn * (1.0 - n * n);
                            double dr = dnPre * uns[t][i];
                            double dzPre = dz * z * (1.0 - z);
                            double drPre = dr * r * (1.0 - r);
                            g[OBN + i] += dnPre;
                            g[OBZ + i] += dzPre;
                            g[OBR + i] += drPre;
                            for (int j = 0; j < IN; j++) {
                                g[OWN + i * IN + j] += dnPre * xs[t][j];
                                g[OWZ + i * IN + j] += dzPre * xs[t][j];
                                g[OWR + i * IN + j] += drPre * xs[t][j];
                            }
                            for (int k = 0; k < H; k++) {
                                double hp = hs[t][k];
                                g[OUN + i * H + k] += dnPre * r * hp;
                                g[OUZ + i * H + k] += dzPre * hp;
                                g[OUR + i * H + k] += drPre * hp;
                                dhPrev[k] += m.p[OUN + i * H + k] * dnPre * r
                                        + m.p[OUZ + i * H + k] * dzPre
                                        + m.p[OUR + i * H + k] * drPre;
                            }
                        }
                        dhNext = dhPrev;
                    }
                }
                if (steps == 0) {
                    continue;
                }
                double norm = 0;
                for (int i = 0; i < NP; i++) {
                    g[i] /= steps;
                    norm += g[i] * g[i];
                }
                norm = Math.sqrt(norm);
                double scale = norm > 1.0 ? 1.0 / norm : 1.0;
                step++;
                double b1c = 1.0 - Math.pow(0.9, step);
                double b2c = 1.0 - Math.pow(0.999, step);
                for (int i = 0; i < NP; i++) {
                    double gi = g[i] * scale;
                    mA[i] = 0.9 * mA[i] + 0.1 * gi;
                    vA[i] = 0.999 * vA[i] + 0.001 * gi * gi;
                    m.p[i] -= lr * (mA[i] / b1c) / (Math.sqrt(vA[i] / b2c) + 1e-8);
                }
            }
            last = epCount == 0 ? 0 : epLoss / (epCount * 2.0);
        }

        m.samples = data.size() + (base != null ? base.samples : 0);
        m.loss = last;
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
        double[] st = NeuroRotation.profileStats(data);
        if (st != null) {
            boolean had = base != null && base.speedP95 > 0;
            m.speedP95 = had ? 0.5 * (st[0] + base.speedP95) : st[0];
            m.accelP95 = had ? 0.5 * (st[1] + base.accelP95) : st[1];
            m.dirChangeRate = had ? 0.5 * (st[2] + base.dirChangeRate) : st[2];
        }
        return m;
    }

    private static double clip(double v, double lim) {
        return Math.max(-lim, Math.min(lim, v));
    }
}
