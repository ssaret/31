package com.silentaura.client;

import com.mojang.blaze3d.platform.InputConstants;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.keybinding.v1.KeyBindingHelper;
import net.minecraft.client.KeyMapping;
import net.minecraft.client.Minecraft;
import net.minecraft.client.player.LocalPlayer;
import net.minecraft.network.chat.Component;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.effect.MobEffects;
import net.minecraft.world.entity.player.Player;
import net.fabricmc.fabric.api.client.message.v1.ClientReceiveMessageEvents;
import net.fabricmc.fabric.api.client.networking.v1.ClientPlayConnectionEvents;
import net.minecraft.util.Mth;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.Vec3;
import org.lwjgl.glfw.GLFW;

import java.util.Locale;
import java.util.regex.Pattern;
import java.util.concurrent.ThreadLocalRandom;

public class SilentAuraClient implements ClientModInitializer {
    public static boolean prioritizeCrits = true;
    // Сброс спринта после удара: ticks > 0 фиксирует длительность, 0 = по пингу (2-3 тика)
    public static int sprintResetTicks = 1;
    // true = как ручной W-tap: на время сброса отпускается вперёд (без лишних пакетов), false = только setSprinting(false)
    public static boolean sprintResetLegit = true;
    private static KeyMapping toggleKey;
    private static KeyMapping guiKey;

    private static int groundedReadyTicks = 0;
    private static int humanDelayTicks = -1;
    private static int sprintSuppressTicks = 0;
    private static int gateTicks = 0;
    private static int gateNoHit = 0;
    private static int gateWait = 0;
    private static int gateAttacks = 0;

    @Override
    public void onInitializeClient() {
        SALog.init();
        FriendManager.init();
        registerLogHooks();

        toggleKey = KeyBindingHelper.registerKeyBinding(new KeyMapping(
                "key.silent-aura.toggle",
                InputConstants.Type.KEYSYM,
                GLFW.GLFW_KEY_R,
                KeyMapping.Category.MISC
        ));

        guiKey = KeyBindingHelper.registerKeyBinding(new KeyMapping(
                "key.silent-aura.gui",
                InputConstants.Type.KEYSYM,
                GLFW.GLFW_KEY_RIGHT_SHIFT,
                KeyMapping.Category.MISC
        ));

        ClientTickEvents.START_CLIENT_TICK.register(NeuroRotation::onStartTick);
        ClientTickEvents.END_CLIENT_TICK.register(this::onEndTick);
        NeuroCommands.register();
        Settings.load();
    }

    private static final Pattern ANTICHEAT_CHAT = Pattern.compile(
            "(?i)flag|grim|vulcan|polar|violation|\\bvl\\b|cheat|setback|anti-?cheat|kick|banned|suspicious");

    private void registerLogHooks() {
        ClientPlayConnectionEvents.JOIN.register((handler, sender, client) -> SALog.sessionInfo(client, "join"));
        ClientPlayConnectionEvents.DISCONNECT.register((handler, client) -> SALog.sessionInfo(client, "disconnect"));
        ClientReceiveMessageEvents.GAME.register((message, overlay) -> {
            String text = message.getString();
            if (!overlay && ANTICHEAT_CHAT.matcher(text).find()) {
                SALog.event("CHAT", "%s", text);
            }
        });
    }

    private void onEndTick(Minecraft client) {
        while (guiKey.consumeClick()) {
            if (client.screen == null && client.player != null) {
                client.setScreen(new SilentAuraScreen());
            }
        }
        while (toggleKey.consumeClick()) {
            RotationManager.enabled = !RotationManager.enabled;
            SALog.sessionInfo(client, RotationManager.enabled ? "toggle-on" : "toggle-off");
            resetTickCounters();
            sprintSuppressTicks = 0;

            if (client.player != null) {
                int ping = Math.round(PingTracker.getSmoothedPingMs());
                float reach = PingTracker.getEffectiveAttackReach(RotationManager.baseAttackReach);
                String status = RotationManager.enabled
                        ? String.format(Locale.ROOT, "§aON §7(%dms | %.2fm | 65%%)", ping, reach)
                        : "§cOFF";
                client.player.displayClientMessage(
                        Component.literal("SilentAura: " + status),
                        true
                );
            }
        }

        if (client.player == null || client.level == null || client.gameMode == null) {
            RotationManager.hardReset(client);
            PingTracker.reset();
            resetTickCounters();
            sprintSuppressTicks = 0;
        }
    }

    public static void tickStateTimers() {
        if (sprintSuppressTicks > 0) {
            sprintSuppressTicks--;
        }
    }

    public static boolean isForwardReleased() {
        return sprintResetLegit && sprintSuppressTicks > 0;
    }

    public static boolean isSprintSuppressed() {
        return sprintSuppressTicks > 0;
    }

    public static void resetTickCounters() {
        groundedReadyTicks = 0;
        humanDelayTicks = -1;
    }

    public static void onPreTickCombat(Minecraft client) {
        if (client.player == null || client.level == null || client.gameMode == null) {
            return;
        }

        Player target = RotationManager.getTarget();
        if (target == null) {
            return;
        }
        if (!RotationManager.canHitTarget(client)) {
            gateNoHit++;
        } else if (!canAttack(client)) {
            gateWait++;
        } else {
            performAttack(client, target);
            resetTickCounters();
            gateAttacks++;
        }
        if (++gateTicks >= 40) {
            SALog.event("GATES", "last40ticks noHit=%d waitCooldownCritDelay=%d attacks=%d", gateNoHit, gateWait, gateAttacks);
            gateTicks = 0;
            gateNoHit = 0;
            gateWait = 0;
            gateAttacks = 0;
        }
    }

    private static boolean canAttack(Minecraft client) {
        LocalPlayer player = client.player;
        if (player == null) {
            return false;
        }

        if (player.isUsingItem()) {
            resetTickCounters();
            return false;
        }

        // Пинг-компенсированный порог шкалы перезарядки (0.985 - 1.000)
        float requiredScale = PingTracker.getRequiredCooldownScale();
        if (player.getAttackStrengthScale(0.5f) < requiredScale) {
            resetTickCounters();
            return false;
        }

        if (!prioritizeCrits || isCritImpossible(player)) {
            return checkHumanDelay();
        }

        if (!player.onGround()) {
            groundedReadyTicks = 0;
            humanDelayTicks = -1;
            return isCriticalPhase(player);
        }

        boolean hasHeadroom = client.level != null
                && client.level.noCollision(player, player.getBoundingBox().move(0.0, 0.5, 0.0));
        if (client.options.keyJump.isDown() && hasHeadroom) {
            resetTickCounters();
            return false;
        }

        groundedReadyTicks++;
        if (groundedReadyTicks < 2) {
            return false;
        }

        return checkHumanDelay();
    }

    private static boolean checkHumanDelay() {
        if (humanDelayTicks < 0) {
            // При высоком пинге (> 85 мс) не добавляем лишний тик задержки, чтобы не терять темп
            if (PingTracker.getSmoothedPingMs() > 85.0f) {
                humanDelayTicks = 0;
            } else if (RotationManager.neuralMode && NeuroRotation.hasModel()) {
                humanDelayTicks = NeuroRotation.sampleAttackSlack();
            } else {
                humanDelayTicks = ThreadLocalRandom.current().nextInt(100) < 35 ? 1 : 0;
            }
        }
        if (humanDelayTicks > 0) {
            humanDelayTicks--;
            return false;
        }
        return true;
    }

    private static void performAttack(Minecraft client, Player target) {
        LocalPlayer player = client.player;
        if (player == null || client.gameMode == null) {
            return;
        }

        if (prioritizeCrits && isCriticalPhase(player) && player.isSprinting()) {
            player.setSprinting(false);
            sprintSuppressTicks = sprintResetTicks > 0 ? sprintResetTicks : PingTracker.getSprintSuppressTicks();
        }

        logAttack(client, player, target);
        client.gameMode.attack(player, target);
        player.swing(InteractionHand.MAIN_HAND);
    }

    private static void logAttack(Minecraft client, LocalPlayer player, Player target) {
        Vec3 eye = player.getEyePosition();
        AABB box = target.getBoundingBox();
        Vec3 closest = new Vec3(
                Mth.clamp(eye.x, box.minX, box.maxX),
                Mth.clamp(eye.y, box.minY, box.maxY),
                Mth.clamp(eye.z, box.minZ, box.maxZ));
        SALog.event("ATTACK", "target=%s reach=%.4f cd=%.3f sprint=%b ground=%b fall=%.3f vy=%.4f ping=%dms jitter=%.1f srvRot=(%.4f, %.4f) crit=%b",
                target.getName().getString(), eye.distanceTo(closest), player.getAttackStrengthScale(0.5f),
                player.isSprinting(), player.onGround(), player.fallDistance, player.getDeltaMovement().y,
                PingTracker.getRawPingMs(), PingTracker.getJitterMs(),
                RotationManager.getServerYRot(), RotationManager.getServerXRot(),
                isCriticalPhase(player));
    }

    private static boolean isCriticalPhase(LocalPlayer player) {
        return !player.onGround()
                && player.fallDistance > PingTracker.getCritFallThreshold()
                && player.getDeltaMovement().y < PingTracker.getCritVerticalVelocityThreshold()
                && !isCritImpossible(player);
    }

    private static boolean isCritImpossible(LocalPlayer player) {
        return player.isInWater()
                || player.isInLava()
                || player.onClimbable()
                || player.hasEffect(MobEffects.BLINDNESS)
                || player.isPassenger();
    }
}
