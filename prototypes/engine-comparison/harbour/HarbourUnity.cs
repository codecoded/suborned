using System;
using UnityEngine;

public sealed class HarbourUnity : MonoBehaviour
{
    void Start()
    {
        try
        {
            HarbourTrial.Run(Environment.GetCommandLineArgs());
            Application.Quit(0);
        }
        catch (Exception error)
        {
            Debug.LogException(error);
            Application.Quit(1);
        }
    }
}
