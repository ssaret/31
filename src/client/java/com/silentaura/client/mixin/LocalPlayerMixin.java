package com.silentaura.client.mixin;

import com.silentaura.client.PingTracker;
import com.silentaura.client.RotationManager;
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

        PingTracker.update(client);
        SilentAuraClient.tickStateTimers();

        if (client.screen != null) {
            RotationManager.clearTargetAndReturn(client);
            SilentAuraClient.resetTickCounters();
            return;
        }

        RotationManager.updateTarget(client);

        if (RotationManager.enabled && RotationManager.hasRotation()) {
            applyServerRotation();
            try {
                SilentAuraClient.onPreTickCombat(client);
            } finally {
                restoreClientRotation();
            }
        }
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
    }

    @Inject(method = "sendPosition", at = @At("RETURN"))
    private void onSendPositionReturn(CallbackInfo ci) {
        restoreClientRotation();
    }

    @Unique
    private void applyServerRotation() {
        if (RotationManager.enabled && RotationManager.hasRotation()) {
            LocalPlayer player = (LocalPlayer) (Object) this;
            this.savedYRot = player.getYRot();
            this.savedXRot = player.getXRot();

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
        }
    }
}
