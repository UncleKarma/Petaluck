material {
    name: PinkRosePetalSSS,
    shadingModel: lit,
    customSurfaceShading: true,
    doubleSided: true,
    culling: none,
    requires: [uv0, normal, tangent],
    parameters: [
        {type: sampler2d, name: baseColorMap},
        {type: sampler2d, name: normalMap},
        {type: sampler2d, name: ormMap},
        {type: sampler2d, name: thicknessMap},
        {type: sampler2d, name: subsurfaceMap},
        {type: float4, name: petalTint, default: [1.0, 1.0, 1.0, 1.0], colorSpace: srgb},
        {type: float, name: roughnessScale, default: 1.0},
        {type: float, name: normalStrength, default: 0.45},
        {type: float, name: thicknessScale, default: 0.8},
        {type: float, name: sssStrength, default: 0.65},
        {type: float, name: scatterPower, default: 5.0},
        {type: float, name: reflectance, default: 0.38},
        {type: float, name: useTextures, default: 1.0},
        {type: float, name: dataMapsSRGBImport, default: 1.0}
    ]
}
fragment {
    float petalThickness;
    vec3 petalScatterColor;
    vec3 petalSRGBToLinear(vec3 c) {
        return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
    }
    // The current Editor imports PNG samplers as sRGB by default.
    // Restore the authored numeric signal for normal / ORM / thickness maps.
    vec3 petalDataSample(vec3 c) {
        vec3 raw = mix(c*12.92, 1.055*pow(max(c,vec3(0.0)),vec3(1.0/2.4))-0.055, step(vec3(0.0031308),c));
        return mix(c,raw,materialParams.dataMapsSRGBImport);
    }
    void material(inout MaterialInputs material) {
        vec2 uv = getUV0();
        float enabled = materialParams.useTextures;
        vec3 color = mix(petalSRGBToLinear(vec3(0.90, 0.48, 0.59)), texture(materialParams_baseColorMap, uv).rgb, enabled);
        vec3 orm = mix(vec3(1.0, 0.53, 0.0), petalDataSample(texture(materialParams_ormMap, uv).rgb), enabled);
        vec3 n = petalDataSample(texture(materialParams_normalMap, uv).xyz) * 2.0 - 1.0;
        material.normal = normalize(mix(vec3(0.0, 0.0, 1.0), vec3(n.xy * materialParams.normalStrength, max(n.z, 0.1)), enabled));
        prepareMaterial(material);
        material.baseColor = vec4(color * materialParams.petalTint.rgb, 1.0);
        material.metallic = 0.0;
        material.roughness = clamp(orm.g * materialParams.roughnessScale, 0.08, 1.0);
        material.reflectance = materialParams.reflectance;
        material.ambientOcclusion = orm.r;
        float thickness = mix(0.45, petalDataSample(texture(materialParams_thicknessMap, uv).rgb).r, enabled);
        petalThickness = clamp(thickness * materialParams.thicknessScale, 0.02, 0.98);
        vec3 scatter = mix(petalSRGBToLinear(vec3(0.94, 0.38, 0.45)), texture(materialParams_subsurfaceMap, uv).rgb, enabled);
        petalScatterColor = scatter * materialParams.petalTint.rgb;
        material.sheenColor = vec3(0.045, 0.025, 0.03);
        material.sheenRoughness = 0.75;
    }
    vec3 surfaceShading(const MaterialInputs m, const ShadingData s, const LightData light) {
        vec3 N = getWorldNormalVector();
        vec3 V = getWorldViewVector();
        vec3 L = light.l;
        vec3 H = normalize(V + L + vec3(0.00001));
        float nl = dot(N, L);
        float NoL = max(nl, 0.0);
        float NoV = max(dot(N,V), 0.001);
        float NoH = max(dot(N,H), 0.0);
        float VoH = max(dot(V,H), 0.0);
        float a = max(s.roughness, 0.035);
        float a2 = a*a;
        float d = NoH*NoH*(a2-1.0)+1.0;
        float D = a2 / max(3.14159265*d*d, 0.00001);
        float gv = NoL * sqrt(NoV*NoV*(1.0-a2)+a2);
        float gl = NoV * sqrt(NoL*NoL*(1.0-a2)+a2);
        float visibilityGGX = 0.5/max(gv+gl, 0.00001);
        vec3 F = s.f0+(1.0-s.f0)*pow(1.0-VoH,5.0);
        vec3 specular = D*visibilityGGX*F*NoL;
        float strength = clamp(materialParams.sssStrength, 0.0, 1.0);
        float wrap = 0.35*strength;
        float wrapped = max((nl+wrap)/(1.0+wrap),0.0)/(1.0+wrap);
        vec3 diffuse = (1.0-F)*s.diffuseColor * (wrapped/3.14159265);
        float forward = pow(max(dot(V,-L),0.0), max(materialParams.scatterPower,0.1));
        float back = max(-nl,0.0);
        float transmission = exp(-petalThickness*3.4);
        vec3 scatter = petalScatterColor * strength * transmission * back * (0.35+0.65*forward)/3.14159265;
        vec3 radiance = light.colorIntensity.rgb * light.colorIntensity.w * light.attenuation;
        return ((diffuse+specular)*light.visibility + scatter*light.visibility)*radiance;
    }
}
