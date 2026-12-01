material {
    name: PetalTwoWay,
    shadingModel: lit,
    customSurfaceShading: true,
    doubleSided: true,
    culling: none,
    blending: fade,
    requires: [uv0, uv1],
    parameters: [
        {type: sampler2d, name: baseColorMap},
        {type: sampler2d, name: normalMap},
        {type: sampler2d, name: surfaceMap},
        {type: float, name: wrapAmount, default: 0.4},
        {type: float, name: transmissionStrength, default: 0.65},
        {type: float, name: thicknessScale, default: 0.8},
        {type: float, name: absorption, default: 2.8},
        {type: float, name: roughnessScale, default: 1.0},
        {type: float, name: normalStrength, default: 0.4},
        {type: float, name: reflectance, default: 0.38},
        {type: float, name: petalUV, default: 0.0},
        {type: float, name: shade, default: 1.0},
        {type: float, name: opacity, default: 1.0}
    ]
}
fragment {
    float petalTransmittance;
    vec3 petalTransmissionColor;
    void material(inout MaterialInputs material) {
        vec2 uv = mix(getUV0(), getUV1(), materialParams.petalUV);
        vec3 color = texture(materialParams_baseColorMap, uv).rgb * materialParams.shade;
        // Linear channels: occlusion, perceptual roughness, metallic, optical thickness.
        vec4 surface = texture(materialParams_surfaceMap, uv);
        vec3 n = texture(materialParams_normalMap, uv).xyz * 2.0 - 1.0;
        material.normal = normalize(vec3(n.xy * materialParams.normalStrength, max(n.z, 0.1)));
        prepareMaterial(material);
        material.baseColor = vec4(color * materialParams.opacity, materialParams.opacity);
        material.metallic = surface.b;
        material.roughness = clamp(surface.g * materialParams.roughnessScale, 0.18, 1.0);
        material.reflectance = clamp(materialParams.reflectance, 0.0, 1.0);
        material.ambientOcclusion = clamp(surface.r, 0.0, 1.0);
        float thickness = max(surface.a * materialParams.thicknessScale, 0.0);
        petalTransmittance = exp2(-max(materialParams.absorption, 0.0) * thickness * 1.442695);
        petalTransmissionColor = material.baseColor.rgb;
    }
    vec3 surfaceShading(const MaterialInputs m, const ShadingData s, const LightData light) {
        const float INV_PI = 0.318309886;
        vec3 V = normalize(getWorldViewVector());
        vec3 N = normalize(getWorldNormalVector());
        // Explicit view-facing normal keeps front/back behavior symmetric.
        N *= dot(N, V) >= 0.0 ? 1.0 : -1.0;
        vec3 L = light.l;
        vec3 H = normalize(V + L + vec3(0.00001));
        float nl = dot(N, L);
        float NoL = max(nl, 0.0);
        float NoV = max(dot(N, V), 0.001);
        float NoH = max(dot(N, H), 0.0);
        float VoH = clamp(dot(V, H), 0.0, 1.0);
        float a = max(s.roughness, 0.035);
        float a2 = a * a;
        float d = NoH * NoH * (a2 - 1.0) + 1.0;
        float D = a2 * INV_PI / max(d * d, 0.00001);
        float gv = NoL * sqrt(NoV * NoV * (1.0 - a2) + a2);
        float gl = NoV * sqrt(NoL * NoL * (1.0 - a2) + a2);
        float visibilityGGX = 0.5 / max(gv + gl, 0.00001);
        float fresnel = 1.0 - VoH;
        float fresnel2 = fresnel * fresnel;
        vec3 F = s.f0 + (1.0 - s.f0) * fresnel2 * fresnel2 * fresnel;
        vec3 specular = D * visibilityGGX * F * NoL;

        float wrap = clamp(materialParams.wrapAmount, 0.0, 1.0);
        float normalization = 1.0 / ((1.0 + wrap) * (1.0 + wrap));
        float frontWrap = max(nl + wrap, 0.0) * normalization;
        float backWrap = max(-nl + wrap, 0.0) * normalization;
        float transmission = clamp(materialParams.transmissionStrength, 0.0, 1.0)
            * petalTransmittance;
        float forward = max(dot(V, -L), 0.0);
        forward *= forward;
        forward *= forward;
        // Broad transmission throughout the blade, with a weak forward peak.
        // Optical density already attenuates the root and veins above.
        float transmissionLobe = mix(0.80, 1.0, forward);
        vec3 reflection = s.diffuseColor * (1.0 - transmission) * frontWrap;
        vec3 through = petalTransmissionColor * transmission * backWrap * transmissionLobe;
        vec3 diffuse = (1.0 - s.f0) * (reflection + through) * INV_PI;
        vec3 radiance = light.colorIntensity.rgb * light.colorIntensity.w * light.attenuation;
        return (diffuse + specular) * radiance * light.visibility;
    }
}
