using System;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;

public static class HarbourBuild
{
    public static void Build()
    {
        const string scenePath = "Assets/HarbourLogic.unity";
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        new GameObject("Harbour simulation").AddComponent<HarbourUnity>();
        EditorSceneManager.SaveScene(scene, scenePath);
        PlayerSettings.productName = "Harbour Logic";
        PlayerSettings.SetScriptingBackend(NamedBuildTarget.Standalone, ScriptingImplementation.Mono2x);
        UnityEditor.OSXStandalone.UserBuildSettings.architecture = UnityEditor.Build.OSArchitecture.ARM64;
        var path = Environment.GetEnvironmentVariable("HARBOUR_BUILD");
        var result = BuildPipeline.BuildPlayer(new[] { scenePath }, path, BuildTarget.StandaloneOSX, BuildOptions.None);
        if (result.summary.result != BuildResult.Succeeded) throw new Exception(result.summary.result.ToString());
    }
}
