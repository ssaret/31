package com.silentaura.client.mixin;

import com.silentaura.client.RotationManager;
import com.silentaura.client.SilentAuraClient;
import net.minecraft.client.Minecraft;
import net.minecraft.client.player.ClientInput;
import net.minecraft.client.player.KeyboardInput;
import net.minecraft.util.Mth;
import net.minecraft.world.phys.Vec2;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(KeyboardInput.class)
public abstract class KeyboardInputMixin extends ClientInput {

    @Inject(method = "tick", at = @At("RETURN"))
    private void onTickReturn(CallbackInfo ci) {
        Minecraft client = Minecraft.getInstance();
        if (client.player == null) {
            return;
        }

        // Удерживаем выключенный спринт во время короткого окна после крита (против Vulcan Sprint flicker)
        if (SilentAuraClient.isSprintSuppressed()) {
            client.player.setSprinting(false);
        }

        if (!RotationManager.enabled || !RotationManager.moveFix || !RotationManager.hasRotation()) {
            return;
        }

        float sideways = this.moveVector.x;
        float forward = this.moveVector.y;

        if (sideways == 0.0f && forward == 0.0f) {
            return;
        }

        float deltaYaw = Mth.wrapDegrees(client.player.getYRot() - RotationManager.getServerYRot());
        double rad = Math.toRadians(deltaYaw);
        double cos = Math.cos(rad);
        double sin = Math.sin(rad);

        float newSideways = (float) (sideways * cos - forward * sin);
        float newForward = (float) (forward * cos + sideways * sin);

        if (RotationManager.strictMovementQuantization) {
            newSideways = Math.round(Mth.clamp(newSideways, -1.0f, 1.0f));
            newForward = Math.round(Mth.clamp(newForward, -1.0f, 1.0f));
        }

        this.moveVector = new Vec2(newSideways, newForward);

        // В ванильной физике спринт при движении вбок или назад невозможен (Grim Simulation)
        if (newForward <= 0.0f && !client.player.isSwimming()) {
            client.player.setSprinting(false);
        }
    }
}
