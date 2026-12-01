material {
    name: PinkRosePetalTwoSidedWrap,
    shadingModel: lit,
    customSurfaceShading: true,
    doubleSided: true,
    culling: none,
    requires: [uv0, normal, tangent],
    parameters: [
        {type: sampler2d, name: baseColorMap},
        {type: sampler2d, name: normalMap},
        {type: sampler2d, name: surfaceMap},
        {type: float, name: wrapAmount, default: 0.4},
        {type: float, name: transmissionStrength, default: 0.65},
        {type: float, name: thicknessScale, default: 0.8},
        {type: float, name: absorption, default: 2.8},
        {type: float, name: roughnessScale, default: 1.15},
        {type: float, name: normalStrength, default: 0.4},
        {type: float, name: reflectance, default: 0.38},
        {type: float, name: useTextures, default: 1.0}
    ]
}
fragment {
    float petalTransmittance;
    vec3 petalTransmissionColor;
    void material(inout MaterialInputs material) {
        vec2 uv = getUV0();
        float enabled = clamp(materialParams.useTextures, 0.0, 1.0);
        vec3 color = mix(vec3(0.79, 0.29, 0.39),
            texture(materialParams_baseColorMap, uv).rgb, enabled);
        // Linear data: R=AO, G=roughness, B=optical thickness, A=1.
        vec3 surface = mix(vec3(1.0, 0.53, 0.45),
            texture(materialParams_surfaceMap, uv).rgb, enabled);
        vec3 n = texture(materialParams_normalMap, uv).xyz * 2.0 - 1.0;
        material.normal = normalize(mix(vec3(0.0, 0.0, 1.0),
            vec3(n.xy * materialParams.normalStrength, max(n.z, 0.1)), enabled));
        prepareMaterial(material);
        material.baseColor = vec4(color, 1.0);
        material.metallic = 0.0;
        material.roughness = clamp(surface.g * materialParams.roughnessScale, 0.18, 1.0);
        material.reflectance = clamp(materialParams.reflectance, 0.0, 1.0);
        material.ambientOcclusion = clamp(surface.r, 0.0, 1.0);
        float thickness = max(surface.b * materialParams.thicknessScale, 0.0);
        petalTransmittance = exp2(-max(materialParams.absorption, 0.0) * thickness * 1.442695);
        petalTransmissionColor = color * vec3(1.0, 0.73, 0.8);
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
        float transmissionLobe = 0.45 + 0.55 * forward;
        vec3 reflection = s.diffuseColor * (1.0 - transmission) * frontWrap;
        vec3 through = petalTransmissionColor * transmission * backWrap * transmissionLobe;
        vec3 diffuse = (1.0 - s.f0) * (reflection + through) * INV_PI;
        vec3 radiance = light.colorIntensity.rgb * light.colorIntensity.w * light.attenuation;
        return (diffuse + specular) * radiance * light.visibility;
    }
}
