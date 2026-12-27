package com.silentaura.client.mixin;

import com.silentaura.client.RotationManager;
import net.minecraft.client.Minecraft;
import net.minecraft.client.renderer.entity.LivingEntityRenderer;
import net.minecraft.client.renderer.entity.state.LivingEntityRenderState;
import net.minecraft.util.Mth;
import net.minecraft.world.entity.LivingEntity;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/** Визуально поворачивает голову своей модели туда, куда реально смотрит серверная ротация (камера не трогается). */
@Mixin(LivingEntityRenderer.class)
public abstract class LivingEntityRendererMixin {

    @Inject(method = "extractRenderState(Lnet/minecraft/world/entity/LivingEntity;Lnet/minecraft/client/renderer/entity/state/LivingEntityRenderState;F)V",
            at = @At("RETURN"), require = 0)
    private void silentAura$headLooksAtTarget(LivingEntity entity, LivingEntityRenderState state, float partialTick, CallbackInfo ci) {
        Minecraft mc = Minecraft.getInstance();
        if (entity != mc.player || !RotationManager.enabled || !RotationManager.hasRotation()) {
            return;
        }
        if (RotationManager.renderMode == 0) {
            return;
        }
        if (RotationManager.renderMode == 2 && RotationManager.hasRenderBody()) {
            // тело смотрит на цель, голова отклоняется от тела не более чем на 75° (как в ванили)
            state.bodyRot = RotationManager.getRenderBodyYaw();
        }
        state.yRot = Mth.clamp(Mth.wrapDegrees(RotationManager.getServerYRot() - state.bodyRot), -75.0f, 75.0f);
        state.xRot = RotationManager.getServerXRot();
    }
}
