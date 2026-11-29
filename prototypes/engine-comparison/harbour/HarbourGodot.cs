using System;
using Godot;

public partial class HarbourGodot : Node
{
    public override void _Ready()
    {
        try
        {
            HarbourTrial.Run(OS.GetCmdlineUserArgs());
            GetTree().Quit();
        }
        catch (Exception error)
        {
            GD.PushError(error.ToString());
            GetTree().Quit(1);
        }
    }
}
