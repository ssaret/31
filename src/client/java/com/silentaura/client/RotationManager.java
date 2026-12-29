package com.silentaura.client;

import net.minecraft.client.Minecraft;
import net.minecraft.util.Mth;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.level.ClipContext;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.HitResult;
import net.minecraft.world.phys.Vec3;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.ThreadLocalRandom;

public class RotationManager {
    public static boolean enabled = false;
    public static final boolean moveFix = false; // move fix убран: античит его детектит
    public static boolean strictMovementQuantization = true;

    // Базовая дистанция удара (адаптируется через PingTracker в пределах 2.80 - 2.95 блока)
    public static float baseAttackReach = 3.00f;
    // Захват цели начинается ближе, а сопровождение держится дальше: гистерезис против мигания цели на границе
    public static float acquireRange = 3.00f;
    public static float trackRange = 3.30f;
    public static float acquireFov = 360.0f;
    public static float lockFov = 360.0f;

    // Эталонная чувствительность из README; реальный шаг мыши всегда берётся из настроек игры
    public static final double CALIBRATED_SENSITIVITY = 0.65;

    // Лимиты скорости поворота в градусах за тик. НЕ откалиброваны под античит, это стартовые значения.
    // Лимит в градусах не зависит от чувствительности: в отсчётах мыши он пересчитывается через реальный GCD.
    public static float calmMaxDegPerTick = 45.0f;
    public static float flickMaxDegPerTick = 60.0f;
    public static float flickSettleDegPerTick = 40.0f;
    public static float returnMaxDegPerTick = 25.0f;

    // Голова (серверная ротация) отклоняется от камеры не более чем на этот угол по yaw и pitch.
    // За пределами конуса камера/тело поворачивается к цели сама.
    public static float maxHeadOffsetDeg = 180.0f;
    public static boolean bodyFollow = false;
    // Режим ротации: false = классическая (исправленная), true = обучаемая нейро-ротация
    public static final boolean neuralMode = false;
    // Предел изменения скорости поворота между тиками (градусов/тик за тик): гасит снапы
    public static float maxAccelDegPerTick = 45.0f;
    private static long lastYawCounts = 0;
    private static long lastPitchCounts = 0;
    public static float bodyTurnMaxDegPerTick = 8.0f;
    public static float bodyTurnFactor = 0.30f;

    public static float calmTrackFactor = 0.75f;
    public static float flickFactor = 0.68f;

    // Внутренний отступ от хитбокса при выборе точки прицеливания
    private static final double AIM_INSET = 0.10;
    private static final double AIM_HOLD_INSET = 0.07;

    private static boolean onTargetHold = false;

    // Зоны прицела: голова -> плечо -> торс, смена каждые 2-3 тика с случайными прыжками (в т.ч. голова -> торс)
    public static boolean zoneCycling = true;
    private static final double[] ZONE_Y = {0.92, 0.80, 0.62};
    private static int zone = 0;
    private static int zoneTicksLeft = 0;
    private static double zoneJitter = 0.0;

    private static double zoneYSmooth = 0.92;

    /** Плавный переход между зонами (без рывков головы): ~30% дистанции за тик. */
    private static void smoothZone() {
        double goal = Mth.clamp(ZONE_Y[zone] + zoneJitter, 0.35, 0.95);
        zoneYSmooth += (goal - zoneYSmooth) * (rotationMode == 2 ? 0.16 : 0.30);
    }

    /** Покой: я стою или цель стоит. Тогда точка прицела не меняется. */
    private static boolean aimFrozen(Minecraft client) {
        if (client.player == null || currentTarget == null) {
            return false;
        }
        Vec3 me = client.player.getDeltaMovement();
        double mySpeedSq = me.x * me.x + me.z * me.z;
        double dx = currentTarget.getX() - currentTarget.xo;
        double dz = currentTarget.getZ() - currentTarget.zo;
        double targetSpeedSq = dx * dx + dz * dz;
        return mySpeedSq < 0.0009 || targetSpeedSq < 0.0009;
    }

    private static void advanceZone(Minecraft client) {
        if (aimFrozen(client)) {
            return; // не в движении: голова остаётся на одной точке
        }
        if (zoneTicksLeft > 0) {
            zoneTicksLeft--;
            return;
        }
        ThreadLocalRandom rng = ThreadLocalRandom.current();
        int r = rng.nextInt(100);
        switch (zone) {
            case 0 -> zone = r < 65 ? 1 : 2;
            case 1 -> zone = r < 60 ? 2 : 0;
            default -> zone = r < 55 ? 0 : 1;
        }
        // реже меняем точку: режим 1 держит 6-10 тиков, режим 2 ещё дольше
        zoneTicksLeft = rotationMode == 2 ? 9 + rng.nextInt(7) : 5 + rng.nextInt(5);
        zoneJitter = (rng.nextDouble() - 0.5) * 0.04;
        SALog.event("ZONE", "aim zone=%s hold=%d", zone == 0 ? "head" : zone == 1 ? "shoulder" : "torso", zoneTicksLeft + 1);
    }

    private static boolean zoneClose(Minecraft client, Vec3 eyePos) {
        if (!zoneCycling || currentTarget == null) {
            return true;
        }
        Vec3 ap = pickAimPoint(client, eyePos, currentTarget, serverYRot, serverXRot);
        return ap != null && getAngleFrom(serverYRot, serverXRot, eyePos, ap) < 3.0f;
    }

    private static Player currentTarget = null;
    private static float serverYRot;
    private static float serverXRot;
    private static boolean hasRotation = false;

    // Ротация, фактически ушедшая на сервер в последнем пакете позиции (его же знает сервер в момент атаки)
    private static float sentYRot;
    private static float sentXRot;
    private static boolean sentValid = false;

    // Реальная ротация камеры на время подмены (нужна KeyboardInput для коррекции движения)
    private static boolean spoofActive = false;
    private static float cameraYRotDuringSpoof;

    // Пауза при смене цели (против Vulcan KillAura Switch-чеков)
    private static int switchCooldownTicks = 0;

    // Анти-бан «отвод»: короткое отклонение прицела в сторону и мгновенный возврат (только между ударами)
    public static boolean fakeDeviation = true;
    /** Режим ротации: 1 = магнит с резким отводом, 2 = плавная с мягким отводом влево/вправо. Переключается на J. */
    public static int rotationMode = 1;

    public static void setRotationMode(int mode) {
        rotationMode = mode;
        fakeTicksLeft = 0;
        fakeRecover = 0;
        fakePostponed = 0;
        fakeNextIn = mode == 2 ? 8 + ThreadLocalRandom.current().nextInt(5) : 10 + ThreadLocalRandom.current().nextInt(9);
        flickBurstTicks = 0;
    }

    /** Огибающая отвода: в режиме 2 отвод набирается и спадает плавно (0.5, 1.0, 0.5). */
    private static float fakeScale() {
        if (rotationMode != 2) {
            return 1.0f;
        }
        return fakeTicksLeft == 2 ? 1.0f : 0.5f;
    }
    /** Вид своей модели: 0 = silent (ваниль, ничего не видно), 1 = голова на цель, 2 = тело и голова на цель. */
    public static int renderMode = 2;
    private static int fakeTicksLeft = 0;
    private static int lostSightTicks = 0;
    private static int fakeNextIn = 14;
    private static int fakePostponed = 0;
    private static int fakeRecover = 0;
    private static float fakeYaw = 0.0f;
    private static float fakePitch = 0.0f;

    /** Своя копия/клон/NPC на своей позиции (в логах цель с dist=0.000) — не цель. */
    private static boolean isSelfLike(Minecraft client, Player t) {
        Player me = client.player;
        if (t == me) {
            return true;
        }
        if (t.getUUID().equals(me.getUUID()) || t.getName().getString().equals(me.getName().getString())) {
            return true;
        }
        double dx = t.getX() - me.getX();
        double dz = t.getZ() - me.getZ();
        return dx * dx + dz * dz < 0.35 * 0.35 && Math.abs(t.getY() - me.getY()) < 1.0;
    }

    // Тело визуально смотрит на цель (с отставанием ровно в 1 тик), голова меняет только точку прицеливания
    private static float bodyYawCur = 0.0f;
    private static float bodyYawPrev = 0.0f;
    private static boolean bodyYawValid = false;

    public static boolean hasRenderBody() {
        return bodyYawValid && enabled && currentTarget != null;
    }

    public static float getRenderBodyYaw() {
        return bodyYawPrev;
    }

    private static void updateBodyYaw(Vec3 eyePos) {
        Vec3 c = currentTarget.getBoundingBox().getCenter();
        float yaw = calculateAngles(eyePos, c)[0];
        float unwrapped = serverYRot + Mth.wrapDegrees(yaw - serverYRot);
        if (!bodyYawValid) {
            bodyYawCur = unwrapped;
            bodyYawPrev = unwrapped;
            bodyYawValid = true;
        } else {
            bodyYawPrev = bodyYawCur;
            bodyYawCur = unwrapped;
        }
    }

    private static Vec3 fallbackAim(Player t) {
        return new Vec3(t.getX(), t.getY() + t.getBbHeight() * 0.7, t.getZ());
    }

    // Состояние баллистического флика
    private static int flickBurstTicks = 0;
    private static int flickTotalTicks = 0;
    private static float flickOvershootYaw = 0.0f;
    private static int critSnapCooldown = 0;

    // Доворот камеры (тела), применяется в конце тика, чтобы клиент интерполировал его плавно
    private static float pendingBodyYaw = 0.0f;
    private static float pendingBodyPitch = 0.0f;

    private static boolean withinCone(Minecraft client, float yaw, float pitch) {
        float camYaw = client.player.getYRot() + pendingBodyYaw;
        float camPitch = Mth.clamp(client.player.getXRot() + pendingBodyPitch, -90.0f, 90.0f);
        return Math.abs(Mth.wrapDegrees(yaw - camYaw)) <= maxHeadOffsetDeg + 0.01f
                && Math.abs(pitch - camPitch) <= maxHeadOffsetDeg + 0.01f;
    }

    /** Считает доворот камеры к цели, если цель вне конуса maxHeadOffsetDeg. Квантуется по сетке мыши. */
    private static void planBodyTurn(Minecraft client, float tgtYaw, float tgtPitch) {
        pendingBodyYaw = 0.0f;
        pendingBodyPitch = 0.0f;
        if (!bodyFollow) {
            return;
        }
        float gcd = getMouseGcd(client);
        float dYaw = Mth.wrapDegrees(tgtYaw - client.player.getYRot());
        float excessYaw = Math.abs(dYaw) - maxHeadOffsetDeg;
        if (excessYaw > 0.0f) {
            float step = Math.min(excessYaw * bodyTurnFactor + 0.5f, bodyTurnMaxDegPerTick);
            step = Math.min(step, excessYaw);
            int counts = Math.max(1, Math.round(step / gcd));
            pendingBodyYaw = Math.signum(dYaw) * Math.min(counts * gcd, Math.max(excessYaw, gcd));
        }
        float dPitch = tgtPitch - client.player.getXRot();
        float excessPitch = Math.abs(dPitch) - maxHeadOffsetDeg;
        if (excessPitch > 0.0f) {
            float step = Math.min(excessPitch * bodyTurnFactor + 0.5f, bodyTurnMaxDegPerTick);
            step = Math.min(step, excessPitch);
            int counts = Math.max(1, Math.round(step / gcd));
            pendingBodyPitch = Math.signum(dPitch) * Math.min(counts * gcd, Math.max(excessPitch, gcd));
        }
    }

    /** Вызывается в конце LocalPlayer.tick: поворачивает камеру к цели. */
    public static void applyBodyTurn(Minecraft client) {
        if (client.player == null || (pendingBodyYaw == 0.0f && pendingBodyPitch == 0.0f)) {
            return;
        }
        float y = pendingBodyYaw;
        float x = pendingBodyPitch;
        pendingBodyYaw = 0.0f;
        pendingBodyPitch = 0.0f;
        float newPitch = Mth.clamp(client.player.getXRot() + x, -90.0f, 90.0f);
        client.player.setYRot(client.player.getYRot() + y);
        client.player.setXRot(newPitch);
        SALog.event("BODYTURN", "camera turned yaw=%.2f pitch=%.2f -> cam=%.2f/%.2f", y, x,
                client.player.getYRot(), client.player.getXRot());
    }

    public static void updateTarget(Minecraft client) {
        pendingBodyYaw = 0.0f;
        pendingBodyPitch = 0.0f;
        if (client.player == null || client.level == null) {
            hardReset(client);
            return;
        }

        if (isSuspended(client.player)) {
            hardReset(client);
            return;
        }

        if (switchCooldownTicks > 0) {
            switchCooldownTicks--;
        }
        if (critSnapCooldown > 0) {
            critSnapCooldown--;
        }

        if (!enabled) {
            if (currentTarget != null) {
                currentTarget = null;
            }
            flickBurstTicks = 0;
            onTargetHold = false;
            smoothReturnToCamera(client);
            return;
        }

        Vec3 eyePos = client.player.getEyePosition();
        float curYaw = hasRotation ? serverYRot : client.player.getYRot();
        float curPitch = hasRotation ? serverXRot : client.player.getXRot();

        boolean sightLost = false;
        if (currentTarget != null && isTrackable(client, currentTarget, eyePos)) {
            if (pickAimPoint(client, eyePos, currentTarget, curYaw, curPitch) == null) {
                sightLost = ++lostSightTicks > 12; // цель за стеной дольше 3 тиков — отпускаем
            } else {
                lostSightTicks = 0;
            }
        } else if (currentTarget != null) {
            sightLost = true;
        }
        if (sightLost) {
            lostSightTicks = 0;
            currentTarget = null;
            flickBurstTicks = 0;
            onTargetHold = false;
            fakeTicksLeft = 0;
            fakeRecover = 0;
        }

        if (currentTarget == null && switchCooldownTicks == 0) {
            currentTarget = client.level.players().stream()
                    .filter(p -> isValidTarget(client, p, eyePos, curYaw, curPitch, acquireRange))
                    .min(Comparator.comparingDouble(p -> {
                        Vec3 visible = pickAimPoint(client, eyePos, p, curYaw, curPitch);
                        if (visible == null) {
                            return Double.MAX_VALUE;
                        }
                        return eyePos.distanceTo(visible) * 12.0 + getAngleFrom(curYaw, curPitch, eyePos, visible) * 0.25;
                    }))
                    .orElse(null);

            if (currentTarget != null) {
                Vec3 firstAim = pickAimPoint(client, eyePos, currentTarget, curYaw, curPitch);
                float entryAngle = firstAim != null ? getAngleFrom(curYaw, curPitch, eyePos, firstAim) : 0.0f;
                if (entryAngle > 34.0f && !(neuralMode && NeuroRotation.hasModel())) {
                    startFlickBurst(entryAngle > 85.0f ? 3 : 2, entryAngle);
                }
            }
        }

        if (currentTarget == null) {
            bodyYawValid = false;
            flickBurstTicks = 0;
            onTargetHold = false;
            smoothReturnToCamera(client);
            return;
        }

        if (!hasRotation) {
            serverYRot = client.player.getYRot();
            serverXRot = client.player.getXRot();
            hasRotation = true;
        }

        // Если текущая ротация уже даёт попадание по цели, поворот не нужен: так нет вращения вокруг цели вплотную
        // и нет лишних пакетов поворота.
        if (zoneCycling) {
            smoothZone();
        }
        if (zoneCycling && client.player.getAttackStrengthScale(0.5f) < 0.9f) {
            advanceZone(client);
        }
        updateFake(client);
        updateBodyYaw(eyePos);
        onTargetHold = fakeTicksLeft == 0 && isOnTarget(client, eyePos, serverYRot, serverXRot, currentTarget)
                && withinCone(client, serverYRot, serverXRot)
                && zoneClose(client, eyePos);
        if (onTargetHold && flickBurstTicks == 0) {
            pendingBodyYaw = 0.0f;
            pendingBodyPitch = 0.0f;
            lastYawCounts = 0;
            lastPitchCounts = 0;
            return;
        }

        Vec3 aimPoint = pickAimPoint(client, eyePos, currentTarget, serverYRot, serverXRot);
        if (aimPoint == null) {
            // Цель не теряем: нет прямой видимости — целимся в корпус
            aimPoint = fallbackAim(currentTarget);
        }

        // упреждение на пол тика движения цели, чтобы голова не отставала
        aimPoint = aimPoint.add((currentTarget.getX() - currentTarget.xo) * 0.5, 0.0,
                (currentTarget.getZ() - currentTarget.zo) * 0.5);
        float[] targetAngles = calculateAngles(eyePos, aimPoint);
        float angularGap = getAngleFrom(serverYRot, serverXRot, eyePos, aimPoint);

        if (flickBurstTicks == 0 && angularGap > 34.0f && !(neuralMode && NeuroRotation.hasModel())) {
            startFlickBurst(angularGap > 85.0f ? 3 : 2, angularGap);
        }

        boolean inCritWindow = !client.player.onGround()
                && client.player.fallDistance > 0.02
                && client.player.getAttackStrengthScale(0.5f) >= 0.88f;
        if (false && flickBurstTicks == 0 && critSnapCooldown == 0 && inCritWindow && angularGap > 9.0f
                && !(neuralMode && NeuroRotation.hasModel())) {
            startFlickBurst(2, angularGap);
            critSnapCooldown = 6;
        }

        float effectiveTargetYaw = targetAngles[0];
        if (rotationMode == 1 && flickBurstTicks > 1 && Math.abs(flickOvershootYaw) > 0.01f) {
            effectiveTargetYaw = Mth.wrapDegrees(effectiveTargetYaw + flickOvershootYaw);
        }

        // Конус головы: цель вне ±maxHeadOffsetDeg => доворачиваем камеру, голову ограничиваем границей конуса
        planBodyTurn(client, effectiveTargetYaw, targetAngles[1]);
        float refYaw = client.player.getYRot() + pendingBodyYaw;
        float refPitch = Mth.clamp(client.player.getXRot() + pendingBodyPitch, -90.0f, 90.0f);
        float clampedYaw = refYaw + Mth.clamp(Mth.wrapDegrees(effectiveTargetYaw - refYaw),
                -maxHeadOffsetDeg, maxHeadOffsetDeg);
        float clampedPitch = Mth.clamp(targetAngles[1], refPitch - maxHeadOffsetDeg, refPitch + maxHeadOffsetDeg);
        if (fakeTicksLeft > 0) {
            float fs = fakeScale();
            clampedYaw += fakeYaw * fs;
            clampedPitch += fakePitch * fs;
        }
        clampedPitch = Mth.clamp(clampedPitch, -90.0f, 90.0f);

        float[] nextAngles = null;
        if (neuralMode && NeuroRotation.hasModel()) {
            nextAngles = NeuroRotation.step(client, serverYRot, serverXRot, clampedYaw, clampedPitch,
                    (float) eyePos.distanceTo(aimPoint), flickMaxDegPerTick);
        }
        if (nextAngles == null) {
            nextAngles = computeDynamicRotation(
                    client, serverYRot, serverXRot, clampedYaw, clampedPitch, true, true);
        }
        serverYRot = nextAngles[0];
        serverXRot = nextAngles[1];

        if (flickBurstTicks > 0) {
            flickBurstTicks--;
            if (flickBurstTicks <= 1) {
                flickOvershootYaw = 0.0f;
            }
        }
    }

    private static void startFlickBurst(int ticks, float angleDegrees) {
        ThreadLocalRandom rng = ThreadLocalRandom.current();
        flickBurstTicks = ticks;
        flickTotalTicks = ticks;

        if (angleDegrees > 65.0f && rng.nextInt(100) < 55) {
            float sign = rng.nextBoolean() ? 1.0f : -1.0f;
            flickOvershootYaw = sign * (2.0f + rng.nextFloat() * 2.5f);
        } else {
            flickOvershootYaw = 0.0f;
        }
    }

    public static void clearTargetAndReturn(Minecraft client) {
        if (currentTarget != null) {
            currentTarget = null;
        }
        fakeTicksLeft = 0;
        fakeRecover = 0;
        flickBurstTicks = 0;
        smoothReturnToCamera(client);
    }

    /** Цель остаётся, пока жива и в trackRange; видимость не обязательна. */
    private static boolean isTrackable(Minecraft client, Player target, Vec3 eyePos) {
        if (target == null || isSelfLike(client, target) || !target.isAlive() || target.isSpectator()) {
            return false;
        }
        if (FriendManager.isFriend(target.getName().getString())) {
            return false;
        }
        return eyePos.distanceTo(getClosestPoint(eyePos, target.getBoundingBox())) <= trackRange;
    }

    /** Идёт ли отвод прицела (или тик возврата после него): в это время триггер-бот не бьёт. */
    public static boolean isFakeBlockingAttack() {
        return fakeDeviation && rotationMode == 1 && (fakeTicksLeft > 0 || fakeRecover > 0);
    }

    /**
     * Планировщик отвода: старт каждые 10-18 тиков (случайно), отвод длится 2 тика.
     * Если удар как раз готов, отвод откладывается максимум на 3 тика, потом всё равно идёт, а удар ждёт его конца.
     */
    private static void updateFake(Minecraft client) {
        if (!fakeDeviation) {
            fakeTicksLeft = 0;
            fakeRecover = 0;
            return;
        }
        if (fakeRecover > 0) {
            fakeRecover--;
        }
        if (fakeNextIn > 0) {
            fakeNextIn--;
        }
        if (fakeTicksLeft > 0) {
            fakeTicksLeft--;
            if (fakeTicksLeft == 0) {
                fakeRecover = 1;
            }
            return;
        }
        if (fakeNextIn > 0) {
            return;
        }
        if (rotationMode == 1 && client.player.getAttackStrengthScale(0.5f) >= 0.9f && fakePostponed < 3) {
            fakePostponed++;
            return;
        }
        fakePostponed = 0;
        ThreadLocalRandom r = ThreadLocalRandom.current();
        if (rotationMode == 2) {
            fireSoftFake(r);
            return;
        }
        fakeTicksLeft = 2;
        fakeNextIn = 10 + r.nextInt(9); // следующий отвод через 10..18 тиков от старта этого
        float mag = 9.0f + r.nextFloat() * 5.0f; // резкий отвод 9-14 градусов
        fakeYaw = 0.0f;
        fakePitch = 0.0f;
        switch (r.nextInt(4)) {
            case 0 -> fakePitch = -mag; // вверх
            case 1 -> fakePitch = mag;  // вниз
            case 2 -> fakeYaw = -mag;   // влево
            default -> fakeYaw = mag;   // вправо
        }
        SALog.event("FAKE", "deviation yaw=%.1f pitch=%.1f ticks=%d next=%d", fakeYaw, fakePitch, fakeTicksLeft, fakeNextIn);
    }

    /** Режим 2: мягкий отвод 3-6 градусов на 3 тика, чаще всего влево/вправо, изредка по диагонали. */
    private static void fireSoftFake(ThreadLocalRandom r) {
        fakeTicksLeft = 3;
        fakeNextIn = 8 + r.nextInt(5); // 8..12 тиков
        float mag = 3.0f + r.nextFloat() * 3.0f;
        float side = r.nextBoolean() ? 1.0f : -1.0f;
        fakeYaw = side * mag;
        fakePitch = 0.0f;
        if (r.nextInt(100) < 20) { // редкая диагональ: влево/вправо + вверх/вниз
            float v = r.nextBoolean() ? 1.0f : -1.0f;
            fakePitch = v * mag * (0.6f + r.nextFloat() * 0.3f);
        }
        SALog.event("FAKE", "soft deviation yaw=%.1f pitch=%.1f ticks=%d next=%d", fakeYaw, fakePitch, fakeTicksLeft, fakeNextIn);
    }

    private static boolean isValidTarget(Minecraft client, Player target, Vec3 eyePos, float yaw, float pitch, float range) {
        if (target == null || isSelfLike(client, target)) {
            return false;
        }
        if (!target.isAlive() || target.isSpectator()) {
            return false;
        }
        if (FriendManager.isFriend(target.getName().getString())) {
            return false;
        }

        Vec3 closest = getClosestPoint(eyePos, target.getBoundingBox());
        if (eyePos.distanceTo(closest) > range) {
            return false;
        }
        return pickAimPoint(client, eyePos, target, yaw, pitch) != null;
    }

    /**
     * Из точек внутри хитбокса (с отступом от краёв) выбирает видимую, до которой нужен наименьший поворот
     * от текущей ротации. Центр или голова не используются как фиксированная цель.
     */
    private static Vec3 pickAimPoint(Minecraft client, Vec3 eyePos, Player target, float yaw, float pitch) {
        AABB box = target.getBoundingBox();

        double leadTicks = Mth.clamp(PingTracker.getOneWayTicks() * 0.42, 0.0, 0.85);
        double leadX = Mth.clamp((target.getX() - target.xo) * leadTicks, -0.12, 0.12);
        double leadZ = Mth.clamp((target.getZ() - target.zo) * leadTicks, -0.12, 0.12);

        double minX = box.minX + AIM_INSET;
        double maxX = box.maxX - AIM_INSET;
        double minZ = box.minZ + AIM_INSET;
        double maxZ = box.maxZ - AIM_INSET;
        double[] xs = {minX, (minX + maxX) * 0.5, maxX};
        double[] zs = {minZ, (minZ + maxZ) * 0.5, maxZ};
        double[] yFractions = (zoneCycling && target == currentTarget)
                ? new double[]{Mth.clamp(zoneYSmooth, 0.35, 0.95)}
                : new double[]{0.32, 0.55, 0.75, 0.90};

        List<Vec3> candidates = new ArrayList<>(xs.length * zs.length * yFractions.length);
        for (double fy : yFractions) {
            double y = Mth.clamp(box.minY + box.getYsize() * fy, box.minY + AIM_INSET, box.maxY - AIM_INSET);
            for (double x : xs) {
                for (double z : zs) {
                    double px = Mth.clamp(x + leadX, box.minX + 0.04, box.maxX - 0.04);
                    double pz = Mth.clamp(z + leadZ, box.minZ + 0.04, box.maxZ - 0.04);
                    candidates.add(new Vec3(px, y, pz));
                }
            }
        }

        candidates.sort(Comparator.comparingDouble(pt -> getAngleFrom(yaw, pitch, eyePos, pt)));

        int checked = 0;
        for (Vec3 point : candidates) {
            if (checked++ >= 8) {
                break;
            }
            if (eyePos.distanceTo(point) <= trackRange + 0.25 && hasLineOfSight(client, eyePos, point)) {
                return point;
            }
        }
        if (yFractions.length == 1) {
            // зона не видна (стена/угол): обычный выбор по всему хитбоксу
            boolean saved = zoneCycling;
            zoneCycling = false;
            try {
                return pickAimPoint(client, eyePos, target, yaw, pitch);
            } finally {
                zoneCycling = saved;
            }
        }
        return null;
    }

    /**
     * Попадает ли луч текущей ротации в слегка уменьшенный хитбокс цели в пределах досягаемости.
     */
    private static boolean isOnTarget(Minecraft client, Vec3 eyePos, float yaw, float pitch, Player target) {
        AABB inner = target.getBoundingBox().inflate(-AIM_HOLD_INSET);
        if (inner.contains(eyePos)) {
            return true;
        }
        Vec3 end = eyePos.add(calculateViewVector(pitch, yaw).scale(baseAttackReach));
        Optional<Vec3> hit = inner.clip(eyePos, end);
        if (hit.isEmpty()) {
            return false;
        }
        Vec3 point = hit.get();
        return eyePos.distanceTo(point) <= baseAttackReach - 0.05 && hasLineOfSight(client, eyePos, point);
    }

    private static boolean hasLineOfSight(Minecraft client, Vec3 start, Vec3 end) {
        if (client.level == null || client.player == null) {
            return false;
        }
        BlockHitResult hit = client.level.clip(new ClipContext(
                start,
                end,
                ClipContext.Block.COLLIDER,
                ClipContext.Fluid.NONE,
                client.player
        ));
        return hit.getType() == HitResult.Type.MISS;
    }

    /**
     * Проверяет попадание луча в пределах динамического пинг-безопасного рича (2.82 - 2.94 блока).
     * Атака уходит в начале тика, до пакета позиции этого тика, поэтому сервер в этот момент знает
     * только ротацию из предыдущего пакета. Удар разрешается, только если цель попадает под луч
     * и с ротацией, которая уже на сервере, и с новой, которая уйдёт в конце этого тика.
     */
    public static boolean canHitTarget(Minecraft client) {
        if (currentTarget == null || !hasRotation || client.player == null || client.level == null) {
            return false;
        }

        float effectiveReach = PingTracker.getEffectiveAttackReach(baseAttackReach);
        Vec3 eyePos = client.player.getEyePosition();

        if (!rayHitsTarget(client, eyePos, serverXRot, serverYRot, effectiveReach)) {
            return false;
        }
        return !sentValid || rayHitsTarget(client, eyePos, sentXRot, sentYRot, effectiveReach);
    }

    private static boolean rayHitsTarget(Minecraft client, Vec3 eyePos, float xRot, float yRot, float effectiveReach) {
        Vec3 lookVec = calculateViewVector(xRot, yRot);
        Vec3 endPos = eyePos.add(lookVec.scale(effectiveReach));

        BlockHitResult blockHit = client.level.clip(new ClipContext(
                eyePos,
                endPos,
                ClipContext.Block.COLLIDER,
                ClipContext.Fluid.NONE,
                client.player
        ));

        double maxAllowedDist = effectiveReach;
        if (blockHit.getType() != HitResult.Type.MISS) {
            maxAllowedDist = eyePos.distanceTo(blockHit.getLocation());
        }

        AABB exactBox = currentTarget.getBoundingBox();
        Optional<Vec3> entityHit = exactBox.clip(eyePos, endPos);

        // При пинге > 55 мс дополнительно учитываем смещение движущейся цели за половину RTT
        if (entityHit.isEmpty() && PingTracker.getOneWayTicks() > 0.55f) {
            double shiftTicks = Mth.clamp(PingTracker.getOneWayTicks() * 0.35, 0.0, 0.65);
            double dx = Mth.clamp((currentTarget.getX() - currentTarget.xo) * shiftTicks, -0.14, 0.14);
            double dz = Mth.clamp((currentTarget.getZ() - currentTarget.zo) * shiftTicks, -0.14, 0.14);
            if (Math.abs(dx) > 0.01 || Math.abs(dz) > 0.01) {
                entityHit = exactBox.move(dx, 0.0, dz).clip(eyePos, endPos);
            }
        }

        if (entityHit.isEmpty()) {
            return false;
        }

        double entityDist = eyePos.distanceTo(entityHit.get());
        return entityDist <= maxAllowedDist && entityDist <= effectiveReach;
    }

    private static void smoothReturnToCamera(Minecraft client) {
        if (!hasRotation || client.player == null) {
            return;
        }

        float clientYRot = client.player.getYRot();
        float clientXRot = client.player.getXRot();

        // Серверный yaw мог накрутить целые обороты. Сдвигаем камеру на кратное 360° (визуально незаметно),
        // чтобы возврат шёл по кратчайшему пути, а в пакетах не было скачка на 360°.
        float turns = Math.round((serverYRot - clientYRot) / 360.0f) * 360.0f;
        if (turns != 0.0f) {
            client.player.setYRot(clientYRot + turns);
            client.player.yRotO += turns;
            clientYRot += turns;
            SALog.event("ROT", "camera yaw shifted by %.0f deg to match accumulated server yaw", turns);
        }

        float diffYaw = Math.abs(clientYRot - serverYRot);
        float diffPitch = Math.abs(clientXRot - serverXRot);

        if (diffYaw < 1.5f && diffPitch < 1.5f) {
            hasRotation = false;
            serverYRot = clientYRot;
            serverXRot = clientXRot;
            return;
        }

        float[] returned = computeDynamicRotation(client, serverYRot, serverXRot, clientYRot, clientXRot, false, false);
        serverYRot = returned[0];
        serverXRot = returned[1];
    }

    public static void hardReset(Minecraft client) {
        currentTarget = null;
        hasRotation = false;
        lastYawCounts = 0;
        lastPitchCounts = 0;
        NeuroRotation.resetState();
        switchCooldownTicks = 0;
        flickBurstTicks = 0;
        critSnapCooldown = 0;
        sentValid = false;
        spoofActive = false;
        onTargetHold = false;
        if (client.player != null) {
            serverYRot = client.player.getYRot();
            serverXRot = client.player.getXRot();
        }
    }

    private static float loggedYRot;
    private static float loggedXRot;
    private static boolean loggedActive = false;
    private static String loggedTargetName = null;

    /**
     * Пишет в лог шаг серверной ротации (в отсчётах мыши и остаток от решётки GCD), смену цели и конец подмены.
     */
    public static void logTick(Minecraft client) {
        if (client.player == null) {
            return;
        }
        String targetName = currentTarget != null ? currentTarget.getName().getString() : null;
        if (targetName != null && !targetName.equals(loggedTargetName)) {
            Vec3 eye = client.player.getEyePosition();
            SALog.event("TARGET", "acquired=%s dist=%.3f flickTicks=%d", targetName,
                    eye.distanceTo(getClosestPoint(eye, currentTarget.getBoundingBox())), flickBurstTicks);
        } else if (targetName == null && loggedTargetName != null) {
            SALog.event("TARGET", "lost=%s", loggedTargetName);
        }
        loggedTargetName = targetName;

        if (!hasRotation) {
            if (loggedActive) {
                SALog.event("ROT", "released camera=(%.4f, %.4f)", client.player.getYRot(), client.player.getXRot());
                loggedActive = false;
            }
            return;
        }
        if (!loggedActive) {
            loggedYRot = client.player.getYRot();
            loggedXRot = client.player.getXRot();
            loggedActive = true;
        }

        float gcd = getMouseGcd(client);
        float dYaw = serverYRot - loggedYRot;
        float dPitch = serverXRot - loggedXRot;
        if (dYaw != 0.0f || dPitch != 0.0f) {
            double yawCounts = dYaw / gcd;
            double pitchCounts = dPitch / gcd;
            SALog.event("ROT", "yaw=%.4f pitch=%.4f dYaw=%.4f dPitch=%.4f counts=(%.3f, %.3f) resid=(%.4f, %.4f) flick=%d hold=%b enabled=%b",
                    serverYRot, serverXRot, dYaw, dPitch, yawCounts, pitchCounts,
                    yawCounts - Math.rint(yawCounts), pitchCounts - Math.rint(pitchCounts),
                    flickBurstTicks, onTargetHold, enabled);
        }
        loggedYRot = serverYRot;
        loggedXRot = serverXRot;
    }

    public static Player getTarget() {
        return currentTarget;
    }

    public static boolean hasRotation() {
        return hasRotation;
    }

    /**
     * Состояния, в которых физика зависит от направления взгляда (полёт на элитрах, транспорт)
     * или клиент шлёт ротацию не через sendPosition: подмену ротации в них не ведём.
     */
    /** Аура работает только с оружием в основной руке: мечи, топоры, булава, трезубец, копья. */
    public static boolean holdingWeapon(Player player) {
        String id = net.minecraft.core.registries.BuiltInRegistries.ITEM
                .getKey(player.getMainHandItem().getItem()).getPath();
        return id.endsWith("_sword") || id.endsWith("_axe") || id.endsWith("_spear")
                || id.equals("mace") || id.equals("trident");
    }

    public static boolean isSuspended(Player player) {
        return !holdingWeapon(player) || player.isPassenger() || player.isFallFlying() || player.isSleeping() || !player.isAlive();
    }

    public static void beginSpoof(float cameraYRot) {
        cameraYRotDuringSpoof = cameraYRot;
        spoofActive = true;
    }

    public static void endSpoof() {
        spoofActive = false;
    }

    /**
     * Реальный yaw камеры независимо от того, идёт ли сейчас подмена ротации игрока.
     */
    public static float getCameraYRot(Player player) {
        return spoofActive ? cameraYRotDuringSpoof : player.getYRot();
    }

    public static void recordSentRotation(float yRot, float xRot) {
        sentYRot = yRot;
        sentXRot = xRot;
        sentValid = true;
    }

    public static float getServerYRot() {
        return serverYRot;
    }

    public static float getServerXRot() {
        return serverXRot;
    }

    /**
     * Квантует угловой поворот строго в целых отсчётах (counts) сенсора мыши
     * под чувствительность 65% (0.2464548° на 1 отсчёт при 800-1000 DPI).
     */
    private static float[] computeDynamicRotation(Minecraft client,
                                                  float currentYaw,
                                                  float currentPitch,
                                                  float targetYaw,
                                                  float targetPitch,
                                                  boolean trackingTarget,
                                                  boolean shortestYawPath) {
        float rawDeltaYaw = shortestYawPath
                ? Mth.wrapDegrees(targetYaw - currentYaw)
                : targetYaw - currentYaw;
        float rawDeltaPitch = targetPitch - currentPitch;

        float totalDistance = (float) Math.hypot(rawDeltaYaw, rawDeltaPitch);
        if (totalDistance < 0.05f) {
            return new float[]{currentYaw, currentPitch};
        }

        float gcd = getMouseGcd(client);
        ThreadLocalRandom rng = ThreadLocalRandom.current();
        float dynamicFactor;
        int maxCounts;
        boolean isSharpFlick = trackingTarget && flickBurstTicks > 0;

        if (isSharpFlick) {
            float phaseProgress = flickTotalTicks > 1
                    ? (float) (flickTotalTicks - flickBurstTicks) / (flickTotalTicks - 1)
                    : 0.5f;
            float ballisticProfile = (flickBurstTicks == 1)
                    ? 0.62f
                    : (0.95f + 0.15f * (float) Math.sin(phaseProgress * Math.PI));
            float jitter = 0.93f + rng.nextFloat() * 0.14f;

            dynamicFactor = 1.0f;
            maxCounts = degToCounts(180.0f, gcd);
        } else if (trackingTarget) {
            float normalizedDist = Mth.clamp(totalDistance / 32.0f, 0.0f, 1.0f);
            float curveMultiplier = 0.72f + 0.45f * (float) Math.sin(normalizedDist * Math.PI * 0.5);
            float jitter = 0.88f + rng.nextFloat() * 0.24f;

            dynamicFactor = 1.0f; // магнит: за тик сразу на точку
            maxCounts = degToCounts(180.0f, gcd);
        } else {
            dynamicFactor = 0.36f + rng.nextFloat() * 0.08f;
            maxCounts = degToCounts(returnMaxDegPerTick, gcd);
        }

        if (rotationMode == 2 && trackingTarget) {
            // плавная ротация: догоняем цель экспонентой без рывков, но не отрываясь от неё
            dynamicFactor = 0.36f + rng.nextFloat() * 0.06f;
            maxCounts = degToCounts(26.0f, gcd);
        }

        float stepYaw = rawDeltaYaw * dynamicFactor;
        float stepPitch = rawDeltaPitch * dynamicFactor;

        long yawCounts = Math.round(stepYaw / gcd);
        long pitchCounts = Math.round(stepPitch / gcd);

        if (rotationMode == 2 && trackingTarget) {
            // сглаживание: шаг плавно перетекает из предыдущего, без перепадов скорости
            yawCounts = Math.round(yawCounts * 0.65 + lastYawCounts * 0.35);
            pitchCounts = Math.round(pitchCounts * 0.65 + lastPitchCounts * 0.35);
        }

        // Ограничение ускорения: скорость поворота не меняется резче, чем на maxAccelDegPerTick за тик
        if (false && trackingTarget) {
            long maxAcc = degToCounts(maxAccelDegPerTick, gcd);
            yawCounts = Math.max(lastYawCounts - maxAcc, Math.min(lastYawCounts + maxAcc, yawCounts));
            pitchCounts = Math.max(lastPitchCounts - maxAcc, Math.min(lastPitchCounts + maxAcc, pitchCounts));
        }

        // Человеческий шум (только при сопровождении цели, в целых отсчётах мыши)
        if (humanNoise && trackingTarget && !isSharpFlick) {
            yawCounts += Math.round(pink(PINK_YAW, rng) * noiseYawDeg / gcd);
            pitchCounts += Math.round(pink(PINK_PITCH, rng) * noisePitchDeg / gcd);
        }

        // Ограничиваем скорость в отсчётах сенсора мыши (800-1000 DPI @ 65% sens)
        double totalCounts = Math.hypot(yawCounts, pitchCounts);
        if (totalCounts > maxCounts) {
            double scale = maxCounts / totalCounts;
            yawCounts = Math.round(yawCounts * scale);
            pitchCounts = Math.round(pitchCounts * scale);
        }

        // Естественная вертикальная дуга при резком горизонтальном флике и защита от нулевого Pitch
        if (trackingTarget && Math.abs(yawCounts) >= 2 && pitchCounts == 0) {
            long arcCounts = isSharpFlick ? rng.nextLong(1, 3) : 1L;
            pitchCounts = rng.nextBoolean() ? arcCounts : -arcCounts;
        }

        if (trackingTarget) {
            lastYawCounts = yawCounts;
            lastPitchCounts = pitchCounts;
        } else {
            lastYawCounts = 0;
            lastPitchCounts = 0;
        }

        float nextYaw = currentYaw + yawCounts * gcd;
        float nextPitch = Mth.clamp(currentPitch + pitchCounts * gcd, -90.0f, 90.0f);
        return new float[]{nextYaw, nextPitch};
    }

    // Розовый шум (фильтр Пола Келле): низкочастотный дрейф + немного тремора, как у руки.
    // Всегда переводится в целые отсчёты мыши, поэтому сетка GCD не нарушается.
    public static boolean humanNoise = true;
    public static float noiseYawDeg = 0.12f;
    public static float noisePitchDeg = 0.08f;
    private static final float[] PINK_YAW = new float[7];
    private static final float[] PINK_PITCH = new float[7];

    private static float pink(float[] b, ThreadLocalRandom rng) {
        float white = rng.nextFloat() * 2.0f - 1.0f;
        b[0] = 0.99886f * b[0] + white * 0.0555179f;
        b[1] = 0.99332f * b[1] + white * 0.0750759f;
        b[2] = 0.96900f * b[2] + white * 0.1538520f;
        b[3] = 0.86650f * b[3] + white * 0.3104856f;
        b[4] = 0.55000f * b[4] + white * 0.5329522f;
        b[5] = -0.7616f * b[5] - white * 0.0168980f;
        float out = b[0] + b[1] + b[2] + b[3] + b[4] + b[5] + b[6] + white * 0.5362f;
        b[6] = white * 0.115926f;
        return out * 0.11f;
    }

    /** Классический шаг с лимитами скорости/ускорения и сеткой мыши (используется neu3). */
    public static float[] classicStep(Minecraft client, float curYaw, float curPitch, float tgtYaw, float tgtPitch) {
        return computeDynamicRotation(client, curYaw, curPitch, tgtYaw, tgtPitch, true, true);
    }

    private static int degToCounts(float degrees, float gcd) {
        return Math.max(1, Math.round(degrees / gcd));
    }

    public static float getMouseGcd(Minecraft client) {
        double sensitivity = client.options != null
                ? client.options.sensitivity().get()
                : CALIBRATED_SENSITIVITY;

        double f = sensitivity * 0.6 + 0.2;
        return (float) (f * f * f * 8.0 * 0.15);
    }

    private static Vec3 calculateViewVector(float xRot, float yRot) {
        float f = xRot * ((float) Math.PI / 180.0f);
        float g = -yRot * ((float) Math.PI / 180.0f);
        float h = Mth.cos(g);
        float i = Mth.sin(g);
        float j = Mth.cos(f);
        float k = Mth.sin(f);
        return new Vec3(i * j, -k, h * j);
    }

    private static Vec3 getClosestPoint(Vec3 eye, AABB box) {
        double x = Mth.clamp(eye.x, box.minX, box.maxX);
        double y = Mth.clamp(eye.y, box.minY, box.maxY);
        double z = Mth.clamp(eye.z, box.minZ, box.maxZ);
        return new Vec3(x, y, z);
    }

    private static float[] calculateAngles(Vec3 from, Vec3 to) {
        double diffX = to.x - from.x;
        double diffY = to.y - from.y;
        double diffZ = to.z - from.z;
        double distXZ = Math.hypot(diffX, diffZ);

        float yaw = (float) (Math.toDegrees(Math.atan2(diffZ, diffX)) - 90.0);
        float pitch = (float) (-Math.toDegrees(Math.atan2(diffY, distXZ)));

        return new float[]{Mth.wrapDegrees(yaw), Mth.clamp(pitch, -90.0f, 90.0f)};
    }

    private static float getAngleFrom(float fromYaw, float fromPitch, Vec3 eyePos, Vec3 targetPos) {
        float[] angles = calculateAngles(eyePos, targetPos);
        float yawDiff = Math.abs(Mth.wrapDegrees(angles[0] - fromYaw));
        float pitchDiff = Math.abs(angles[1] - fromPitch);
        return (float) Math.hypot(yawDiff, pitchDiff);
    }
}
