package com.unclekarma.petaluck

import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.pico.spatial.core.ecs.Entity
import com.pico.spatial.core.ecs.ModelComponent
import com.pico.spatial.core.ecs.resource.AssetBundle
import com.pico.spatial.core.ecs.resource.ShaderGraphMaterial
import com.pico.spatial.core.ecs.resource.TextureResource
import com.unclekarma.petaluck.platform.LaunchActivity
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class PetalMaterialNativeTest {
    @Test fun petalCloneRetainsPackedMapsAndFadesIndependently() {
        ActivityScenario.launch(LaunchActivity::class.java).use {
            runBlocking(Dispatchers.Main) {
                val bundle = withContext(Dispatchers.IO) { AssetBundle.load("asset://petal-material.bundle") }
                try {
                    val prototype = bundle.loadModelSuspend("Scenes/MaterialLibrary")
                    try {
                        val sample = prototype.getChildren().single().getChildren().single { it.getName() == "Sample" }
                        val copy = checkNotNull(sample.clone(Entity.CloneOptions(shouldShareMaterialInstance = false)))
                        try {
                            val original = sample.components[ModelComponent::class.java]!!.materials[0] as ShaderGraphMaterial
                            val material = copy.components[ModelComponent::class.java]!!.materials[0] as ShaderGraphMaterial
                            for (parameter in listOf("baseColorMap", "surfaceMap", "normalMap")) {
                                assertTrue(material.getParameter<TextureResource>(parameter).valid)
                            }
                            material.setParameter("opacity", 0.25f)
                            material.setParameter("petalUV", 1f)
                            assertEquals(0.25f, material.getParameter<Float>("opacity"), 0.001f)
                            assertEquals(1f, material.getParameter<Float>("petalUV"), 0.001f)
                            assertEquals(1f, original.getParameter<Float>("opacity"), 0.001f)
                            assertEquals(0f, original.getParameter<Float>("petalUV"), 0.001f)
                        } finally { copy.destroy() }
                    } finally { prototype.destroy() }
                } finally { bundle.close() }
            }
        }
    }
}
