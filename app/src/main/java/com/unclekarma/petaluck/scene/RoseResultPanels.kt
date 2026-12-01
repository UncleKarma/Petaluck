package com.unclekarma.petaluck.scene

import androidx.compose.animation.core.FastOutSlowInEasing
import com.pico.spatial.core.container.SpatialViewContent
import com.pico.spatial.core.ecs.AccessibilityComponent
import com.pico.spatial.core.ecs.Entity
import com.pico.spatial.core.ecs.OpacityControllerComponent
import com.pico.spatial.core.ecs.TransformComponent
import com.pico.spatial.core.math.Vector3
import com.pico.spatial.ui.foundation.content.SpatialViewAttachments
import com.pico.spatial.ui.foundation.content.setAccessibilityActions

internal enum class RoseResultLabel(val panelId: String, val text: String) {
    Like("rose_result", "喜欢"),
    Dislike("rose_result_dislike", "不喜欢")
}

/** Each attachment draws its text once. Only ECS opacity and visibility change during play. */
internal class RoseResultPanels {
    private val panels = mutableMapOf<RoseResultLabel, Entity>()
    private var content: SpatialViewContent? = null
    private var visiblePanel: Entity? = null
    private var target = ""
    private var shown = ""
    private var alpha = 0f
    private var outgoingAlpha = 0f
    private var elapsed = DURATION

    fun bind(content: SpatialViewContent, attachments: SpatialViewAttachments): Boolean {
        this.content = content
        for (label in RoseResultLabel.entries) {
            val panel = attachments.entity(label.panelId)
            if (panel == null || !panel.valid) {
                panels.remove(label)
                continue
            }
            if (panels[label] === panel) continue
            panel.enabled = false
            panel.components.set(OpacityControllerComponent(0f))
            panel.components.set(AccessibilityComponent("占卜回应", label.text))
            panel.components[TransformComponent::class.java]!!.setPosition(Vector3(0f, .175f, .075f))
            content.addEntity(panel)
            panels[label] = panel
        }
        render()
        return panels.size == RoseResultLabel.entries.size
    }

    fun select(text: String) {
        if (target == text) return
        target = text
        outgoingAlpha = alpha
        elapsed = 0f
        if (text.isEmpty()) {
            elapsed = DURATION
            shown = ""
            alpha = 0f
            render()
        }
    }

    fun advance(dt: Float) {
        if (elapsed >= DURATION) return
        elapsed = (elapsed + dt).coerceAtMost(DURATION)
        if (elapsed < HALF) {
            alpha = outgoingAlpha * (1f - FastOutSlowInEasing.transform(elapsed / HALF))
        } else {
            shown = target
            alpha = FastOutSlowInEasing.transform((elapsed - HALF) / HALF)
        }
        render()
    }

    private fun render() {
        val label = RoseResultLabel.entries.firstOrNull { it.text == shown }
        val next = panels[label]?.takeIf { it.valid && alpha > 0f }
        if (visiblePanel !== next) {
            visiblePanel?.takeIf { it.valid }?.let { previous ->
                previous.enabled = false
                content?.setAccessibilityActions(previous, null) {}
            }
            next?.let {
                content?.setAccessibilityActions(it, "rose.result") {}
                it.components[OpacityControllerComponent::class.java]?.opacity = alpha
                it.enabled = true
            }
            visiblePanel = next
        } else {
            next?.components?.get(OpacityControllerComponent::class.java)?.opacity = alpha
        }
    }

    private companion object {
        const val HALF = .09f
        const val DURATION = 2 * HALF
    }
}
