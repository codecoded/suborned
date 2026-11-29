using System;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

public static class BenchBuild
{
    const string Resources = "Assets/Resources/";
    const string ScenePath = "Assets/Bench.unity";

    static T Load<T>(string file) where T : UnityEngine.Object =>
        AssetDatabase.LoadAssetAtPath<T>(Resources + file);

    static void Prepare()
    {
        var pipeline = Load<UniversalRenderPipelineAsset>("BenchPipeline.asset");
        if (pipeline == null)
        {
            var renderer = ScriptableObject.CreateInstance<UniversalRendererData>();
            renderer.renderingMode = RenderingMode.Forward;
            AssetDatabase.CreateAsset(renderer, Resources + "BenchRenderer.asset");
            pipeline = UniversalRenderPipelineAsset.Create(renderer);
            pipeline.msaaSampleCount = 1;
            pipeline.renderScale = 1;
            pipeline.supportsHDR = false;
            pipeline.supportsCameraDepthTexture = false;
            pipeline.supportsCameraOpaqueTexture = false;
            pipeline.shadowDistance = 0;
            AssetDatabase.CreateAsset(pipeline, Resources + "BenchPipeline.asset");
        }
        GraphicsSettings.defaultRenderPipeline = pipeline;
        QualitySettings.renderPipeline = pipeline;
        QualitySettings.vSyncCount = 0;
        var material = Load<Material>("Bench.mat");
        if (material == null)
        {
            material = new Material(Shader.Find("Suborned/EngineComparison")) { enableInstancing = true };
            AssetDatabase.CreateAsset(material, Resources + "Bench.mat");
        }
        PlayerSettings.productName = "Suborned City Test";
        PlayerSettings.companyName = "Suborned";
        PlayerSettings.defaultScreenWidth = 1280;
        PlayerSettings.defaultScreenHeight = 720;
        PlayerSettings.fullScreenMode = FullScreenMode.Windowed;
        PlayerSettings.macRetinaSupport = false;
        PlayerSettings.enableFrameTimingStats = true;
        PlayerSettings.runInBackground = true;
        PlayerSettings.colorSpace = ColorSpace.Linear;
        PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.StandaloneOSX, false);
        PlayerSettings.SetGraphicsAPIs(BuildTarget.StandaloneOSX, new[] { GraphicsDeviceType.Metal });
        PlayerSettings.SetScriptingBackend(NamedBuildTarget.Standalone, ScriptingImplementation.Mono2x);
        UnityEditor.OSXStandalone.UserBuildSettings.architecture = UnityEditor.Build.OSArchitecture.ARM64;
        if (AssetDatabase.LoadAssetAtPath<SceneAsset>(ScenePath) == null)
        {
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            new GameObject("City system test").AddComponent<CityBench>();
            EditorSceneManager.SaveScene(scene, ScenePath);
        }
        else EditorSceneManager.OpenScene(ScenePath);
        AssetDatabase.SaveAssets();
    }

    public static void Build()
    {
        Prepare();
        string path = Environment.GetEnvironmentVariable("CITY_BUILD");
        var report = BuildPipeline.BuildPlayer(new[] { ScenePath }, path, BuildTarget.StandaloneOSX, BuildOptions.None);
        if (report.summary.result != BuildResult.Succeeded)
            throw new Exception("City system test build failed: " + report.summary.result);
    }

    public static void Play()
    {
        Prepare();
        EditorApplication.isPlaying = true;
    }
}
