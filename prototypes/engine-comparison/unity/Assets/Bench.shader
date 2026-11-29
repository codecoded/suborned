Shader "Suborned/EngineComparison" {
    SubShader {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Opaque" }
        Pass {
            Cull Off
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile_instancing
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            struct Input {
                float4 position : POSITION;
                half4 color : COLOR;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            struct Output { float4 position : SV_POSITION; half4 color : COLOR; };
            Output Vert(Input v) {
                UNITY_SETUP_INSTANCE_ID(v);
                Output o;
                o.position = TransformObjectToHClip(v.position.xyz);
                o.color = v.color;
                return o;
            }
            half4 Frag(Output p) : SV_Target { return p.color; }
            ENDHLSL
        }
    }
}
