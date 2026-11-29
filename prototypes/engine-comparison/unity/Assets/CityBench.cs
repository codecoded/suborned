using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using UnityEngine;
using UnityEngine.Rendering;

public class CityBench : MonoBehaviour
{
    const int Warm = 60, Samples = 300;
    static readonly double MsPerTick = 1000.0 / Stopwatch.Frequency;

    [Serializable] class Result
    {
        public string engine, device, api, scenario;
        public int width, height, blockCount, localPeople, residents, checksum, pageTurns, blockTriangles, personTriangles;
        public bool instancing;
        public double[] frameMs = new double[Samples];
        public double[] gpuMs = new double[Samples], stepMs = new double[Samples];
        public int[] pagingFrames;
    }

    readonly FrameTiming[] timings = new FrameTiming[1];
    readonly Result result = new Result();
    readonly List<int> pageFrames = new List<int>();
    readonly Dictionary<Vector2Int, GameObject> district = new Dictionary<Vector2Int, GameObject>();
    Camera lens;
    Mesh block, person;
    Material finish;
    Matrix4x4[] crowd;
    int[] contacts;
    int radius, centre, frame;
    long previous;
    string output, ready, shot;

    static string Arg(string name, string fallback = "")
    {
        string[] args = Environment.GetCommandLineArgs();
        int i = Array.IndexOf(args, name);
        return i >= 0 && i + 1 < args.Length ? args[i + 1] : fallback;
    }

    static Mesh ReadMesh(BinaryReader input)
    {
        int nv = input.ReadInt32(), ni = input.ReadInt32();
        var points = new Vector3[nv];
        var colors = new Color32[nv];
        var indices = new int[ni];
        for (int i = 0; i < nv; i++)
        {
            points[i] = new Vector3(input.ReadSingle(), input.ReadSingle(), -input.ReadSingle());
            colors[i] = new Color32(input.ReadByte(), input.ReadByte(), input.ReadByte(), input.ReadByte());
        }
        for (int i = 0; i < ni; i++) indices[i] = input.ReadInt32();
        var mesh = new Mesh { vertices = points, colors32 = colors, triangles = indices };
        mesh.RecalculateBounds();
        return mesh;
    }

    void Start()
    {
        QualitySettings.vSyncCount = 0;
        Application.targetFrameRate = 60;
        Application.runInBackground = true;
        result.scenario = Arg("-cityCase", "district");
        ready = Arg("-cityReady");
        shot = Arg("-cityShot");
        output = Arg("-cityOutput");
        bool small = result.scenario == "district", streaming = result.scenario == "crossing";
        radius = small || streaming ? 3 : 6;
        result.localPeople = small ? 128 : 512;
        result.residents = small ? 4096 : streaming ? 65536 : 32768;
        result.blockCount = (radius * 2 + 1) * (radius * 2 + 1);
        contacts = new int[result.residents];
        for (int i = 0; i < contacts.Length; i++) contacts[i] = (i * 13 + 11) & 1023;
        crowd = new Matrix4x4[result.localPeople];
        lens = new GameObject("Camera").AddComponent<Camera>();
        lens.clearFlags = CameraClearFlags.SolidColor;
        lens.backgroundColor = new Color(0.30f, 0.40f, 0.43f);
        lens.fieldOfView = 52;
        lens.nearClipPlane = 0.15f;
        lens.farClipPlane = 120;
        lens.allowHDR = lens.allowMSAA = lens.useOcclusionCulling = false;
        using (var reader = new BinaryReader(new MemoryStream(Resources.Load<TextAsset>("city").bytes)))
        {
            if (reader.ReadUInt32() != 0x31434253) throw new InvalidDataException("City mesh pack");
            block = ReadMesh(reader);
            person = ReadMesh(reader);
        }
        result.blockTriangles = (int)block.GetIndexCount(0) / 3;
        result.personTriangles = (int)person.GetIndexCount(0) / 3;
        finish = Resources.Load<Material>("Bench");
        for (int x = -radius; x <= radius; x++) AddColumn(x);
        result.instancing = SystemInfo.supportsInstancing;
        result.engine = "Unity " + Application.unityVersion;
        result.device = SystemInfo.graphicsDeviceName;
        result.api = SystemInfo.graphicsDeviceType.ToString();
    }

    void AddColumn(int x)
    {
        for (int z = -radius; z <= radius; z++)
        {
            var go = new GameObject("Block");
            go.transform.position = new Vector3(x * 26, 0, -z * 26);
            go.AddComponent<MeshFilter>().sharedMesh = block;
            var renderer = go.AddComponent<MeshRenderer>();
            renderer.shadowCastingMode = ShadowCastingMode.Off;
            renderer.receiveShadows = false;
            renderer.sharedMaterial = finish;
            district.Add(new Vector2Int(x, z), go);
        }
    }

    void Page(int next)
    {
        for (int z = -radius; z <= radius; z++)
        {
            var key = new Vector2Int(centre - radius, z);
            var go = district[key];
            go.SetActive(false);
            Destroy(go);
            district.Remove(key);
        }
        AddColumn(next + radius);
        centre = next;
        pageFrames.Add(frame);
    }

    void Step()
    {
        bool streaming = result.scenario == "crossing";
        float x = streaming ? frame * 0.38f : Mathf.Sin(frame * 0.017f) * 11;
        float z = Mathf.Sin(frame * 0.013f) * 6;
        int next = Mathf.FloorToInt(x / 26);
        if (streaming && next != centre) Page(next);
        Vector3 target = new Vector3(x, 1.05f, -z);
        float pitch = 22.05f * Mathf.Deg2Rad, yaw = 13.11f * Mathf.Deg2Rad;
        lens.transform.position = target + 27 * new Vector3(Mathf.Sin(yaw) * Mathf.Cos(pitch), Mathf.Sin(pitch), -Mathf.Cos(yaw) * Mathf.Cos(pitch));
        lens.transform.LookAt(target);
        if (frame % 6 == 0)
        {
            int tick = frame / 6;
            for (int i = tick % 16; i < contacts.Length; i += 16)
                contacts[i] = (contacts[i] + contacts[(i * 37 + 17) & (contacts.Length - 1)] + 7) & 1023;
        }
        for (int i = 0; i < crowd.Length; i++)
        {
            float cx = ((frame * 2 + i * 37) % 480) * 0.20f - 48 + centre * 26;
            float cz = (i % 5 - 2) * 26 + 11.4f + (i / 5 % 5) * 0.48f;
            crowd[i] = Matrix4x4.Translate(new Vector3(cx, 0, -cz));
        }
        if (result.instancing)
            Graphics.DrawMeshInstanced(person, 0, finish, crowd, crowd.Length, null, ShadowCastingMode.Off, false, 0, lens, LightProbeUsage.Off);
    }

    IEnumerator Capture()
    {
        yield return new WaitForEndOfFrame();
        var tex = new Texture2D(Screen.width, Screen.height, TextureFormat.RGB24, false);
        tex.ReadPixels(new Rect(0, 0, tex.width, tex.height), 0, 0);
        tex.Apply();
        File.WriteAllBytes(shot, ImageConversion.EncodeToPNG(tex));
        Destroy(tex);
    }

    void Update()
    {
        long now = Stopwatch.GetTimestamp();
        FrameTimingManager.CaptureFrameTimings();
        if (frame > Warm)
        {
            int sample = frame - Warm - 1;
            result.frameMs[sample] = (now - previous) * MsPerTick;
            if (FrameTimingManager.GetLatestTimings(1, timings) > 0)
                result.gpuMs[sample] = timings[0].gpuFrameTime;
        }
        previous = now;
        if (frame == Warm + Samples)
        {
            foreach (int value in contacts) result.checksum += value;
            result.pageTurns = pageFrames.Count;
            result.pagingFrames = pageFrames.ToArray();
            result.width = Screen.width;
            result.height = Screen.height;
            File.WriteAllText(output, JsonUtility.ToJson(result));
            enabled = false;
            Application.Quit();
            return;
        }
        long start = Stopwatch.GetTimestamp();
        Step();
        if (frame >= Warm) result.stepMs[frame - Warm] = (Stopwatch.GetTimestamp() - start) * MsPerTick;
        if (shot.Length > 0 && frame == 30) StartCoroutine(Capture());
        if (ready.Length > 0)
        {
            File.WriteAllText(ready, "ready");
#if UNITY_EDITOR
            UnityEditor.EditorApplication.Exit(0);
#else
            Application.Quit();
#endif
        }
        frame++;
    }
}
