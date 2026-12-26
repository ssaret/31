package com.silentaura.client.mixin;

import com.silentaura.client.PingTracker;
import com.silentaura.client.RotationManager;
import com.silentaura.client.SALog;
import com.silentaura.client.SilentAuraClient;
import net.minecraft.client.Minecraft;
import net.minecraft.client.player.LocalPlayer;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Unique;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(LocalPlayer.class)
public abstract class LocalPlayerMixin {

    @Unique
    private float savedYRot;

    @Unique
    private float savedXRot;

    @Unique
    private boolean spoofed;

    @Inject(method = "tick", at = @At("HEAD"))
    private void onTickHead(CallbackInfo ci) {
        Minecraft client = Minecraft.getInstance();
        if (client.player != (Object) this) {
            return;
        }

        SALog.nextTick();
        PingTracker.update(client);
        SilentAuraClient.tickStateTimers();

        if (client.screen != null) {
            RotationManager.clearTargetAndReturn(client);
            SilentAuraClient.resetTickCounters();
            return;
        }

        RotationManager.updateTarget(client);
        RotationManager.logTick(client);

        if (RotationManager.enabled && RotationManager.hasRotation()) {
            applyServerRotation();
            try {
                SilentAuraClient.onPreTickCombat(client);
            } finally {
                restoreClientRotation();
            }
        }
    }

    @Unique
    private int headBodyLogCounter = 0;

    @Inject(method = "tick", at = @At("RETURN"))
    private void onTickReturn(CallbackInfo ci) {
        LocalPlayer player = (LocalPlayer) (Object) this;
        RotationManager.applyBodyTurn(net.minecraft.client.Minecraft.getInstance());
        if (!RotationManager.hasRotation()) {
            return;
        }
        // Голова локальной модели всегда должна следовать камере, а не подменённому серверному yaw
        if (headBodyLogCounter++ % 10 == 0) {
            SALog.event("HEADBODY", "cam=%.2f head=%.2f body=%.2f srv=%.2f", player.getYRot(),
                    player.yHeadRot, player.yBodyRot, RotationManager.getServerYRot());
        }
        // Голова модели рисуется отдельным миксином рендера; логическая yHeadRot остаётся камерой
        player.yHeadRot = player.getYRot();
    }

    @Inject(method = "aiStep", at = @At("HEAD"))
    private void onAiStepHead(CallbackInfo ci) {
        LocalPlayer player = (LocalPlayer) (Object) this;
        if (SilentAuraClient.isSprintSuppressed() && player.isSprinting()) {
            player.setSprinting(false);
        }
        if (RotationManager.moveFix) {
            applyServerRotation();
        }
    }

    @Inject(method = "aiStep", at = @At("RETURN"))
    private void onAiStepReturn(CallbackInfo ci) {
        LocalPlayer player = (LocalPlayer) (Object) this;
        if (SilentAuraClient.isSprintSuppressed() && player.isSprinting()) {
            player.setSprinting(false);
        }
        restoreClientRotation();
    }

    @Inject(method = "sendPosition", at = @At("HEAD"))
    private void onSendPositionHead(CallbackInfo ci) {
        applyServerRotation();
        LocalPlayer player = (LocalPlayer) (Object) this;
        RotationManager.recordSentRotation(player.getYRot(), player.getXRot());
    }

    @Inject(method = "sendPosition", at = @At("RETURN"))
    private void onSendPositionReturn(CallbackInfo ci) {
        restoreClientRotation();
    }

    @Unique
    private void applyServerRotation() {
        LocalPlayer player = (LocalPlayer) (Object) this;
        // Подмена идёт и на пути возврата к камере (enabled уже false), иначе сервер получит резкий скачок
        if (!this.spoofed && RotationManager.hasRotation() && !RotationManager.isSuspended(player)) {
            this.savedYRot = player.getYRot();
            this.savedXRot = player.getXRot();
            RotationManager.beginSpoof(this.savedYRot);

            player.setYRot(RotationManager.getServerYRot());
            player.setXRot(RotationManager.getServerXRot());
            this.spoofed = true;
        }
    }

    @Unique
    private void restoreClientRotation() {
        if (this.spoofed) {
            LocalPlayer player = (LocalPlayer) (Object) this;
            player.setYRot(this.savedYRot);
            player.setXRot(this.savedXRot);
            this.spoofed = false;
            RotationManager.endSpoof();
        }
    }
}
