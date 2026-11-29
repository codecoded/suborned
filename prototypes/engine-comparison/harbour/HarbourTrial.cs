using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using Suborned.Sim;
using FilePath = System.IO.Path;

// Compiled unchanged into both players. Only Game.Step is inside the tick timer.
public static class HarbourTrial
{
    sealed class Ticks
    {
        readonly List<long> samples = new List<long>();
        public void Step(Game game)
        {
            Require(!game.Over, "Unexpected end at " + game.Tick + " " + game.FailText);
            long start = Stopwatch.GetTimestamp();
            game.Step();
            samples.Add(Stopwatch.GetTimestamp() - start);
        }
        public void Until(Game game, Func<bool> done)
        {
            int limit = game.Tick + 40000;
            while (!done() && game.Tick < limit) Step(game);
            Require(done(), "Timed out at tick " + game.Tick);
        }
        public void Write(JWriter w)
        {
            samples.Sort();
            long At(double fraction) => Micros(samples[(int)Math.Ceiling(fraction * samples.Count) - 1]);
            w.Prop("ticks", samples.Count).Prop("p50Us", At(.50)).Prop("p95Us", At(.95))
                .Prop("p99Us", At(.99)).Prop("maxUs", At(1))
                .Prop("ticksOverOne60HzFrame", samples.Count(t => t > Stopwatch.Frequency / 60.0));
        }
    }

    static long Micros(long ticks) => (long)Math.Round(1000000.0 * ticks / Stopwatch.Frequency);
    static long Elapsed(long start) => Micros(Stopwatch.GetTimestamp() - start);
    static void Require(bool ok, string message)
    {
        if (!ok) throw new InvalidOperationException(message);
    }
    static string Argument(string[] args, string key)
    {
        int i = Array.IndexOf(args, key);
        if (i < 0 || i + 1 == args.Length) throw new ArgumentException("Missing " + key);
        return args[i + 1];
    }
    static void Outcome(JWriter w, Game game, Ticks ticks)
    {
        ticks.Write(w);
        w.Prop("finalHash", Hash.Hex(game.ClosingHash())).Prop("checkpoints", game.Checkpoints.Count);
    }

    public static void Run(string[] args)
    {
        string data = Argument(args, "-npcData"), output = Argument(args, "-npcOutput");
        string Read(string file) => File.ReadAllText(FilePath.Combine(data, file));
        var w = new JWriter().Obj();
        long start = Stopwatch.GetTimestamp();
        var inputs = Engine.FromTexts(Read("rulebook.json"), Read("people.rules.json"), Read("handover.site.json"),
            Read("handover.people.json"), Read("handover.provisional.json"), Read("handover.takedown.json"),
            Read("handover.rounds.json"), Read("population.json"), Read("handover.lanes.json"));
        w.Prop("inputLoadUs", Elapsed(start)).Prop("inputs", Hash.Hex(inputs.Hash))
            .Prop("engine", Engine.Version).Prop("mvid", Engine.Mvid).Prop("hz", Game.Hz);
        start = Stopwatch.GetTimestamp();
        var quiet = Open(inputs);
        w.Prop("firstDistrictOpenUs", Elapsed(start));
        var d = quiet.District;
        w.Open("district").Prop("digest", d.Map.Digest).Prop("residents", d.Map.People.Length)
            .Prop("roaming", Enumerable.Range(0, d.Map.People.Length).Count(d.Roams))
            .Prop("streets", d.Map.Streets.Length).Prop("cars", d.Traffic.CarCount)
            .Prop("trams", d.Traffic.TramCount).Prop("robots", d.Traffic.RobotCount).EndObj();
        var ticks = new Ticks();
        w.Open("quiet");
        ticks.Until(quiet, () => quiet.Tick == 1200);
        quiet.Finish();
        Outcome(w, quiet, ticks);
        w.EndObj();
        w.Open("relay");
        Relay(w, inputs, output + ".save.json");
        w.EndObj();
        w.Open("witness");
        Witness(w, inputs, Read("n48.hash").Trim());
        w.EndObj();
        File.WriteAllText(output, w.EndObj().ToString() + "\n");
    }

    static Game Open(Engine.Inputs inputs) => Engine.New(inputs, new Start { District = true, Seed = 9 });

    static void Relay(JWriter w, Engine.Inputs inputs, string file)
    {
        var ticks = new Ticks();
        var game = Open(inputs);
        var d = game.District;
        int first = d.Jobs[0].A;
        string firstId = d.Map.People[first].Id;
        var orderTimes = new List<long>();
        void Issue(string verb, string to = "", string place = "")
        {
            var order = new Order { Tick = game.Tick, Op = "scout", Do = verb, Run = verb == "district-visit",
                Target = firstId, To = to, Approach = place };
            long start = Stopwatch.GetTimestamp();
            var answer = game.Issue(order);
            orderTimes.Add(Elapsed(start));
            Require(answer.ok, verb + " " + answer.why);
        }
        Issue("district-visit");
        ticks.Until(game, () => game.Ops[0].Walk == null);
        Issue("district-back", firstId, "here");
        var route = game.CitizenRoutes(first).First(p => p.Length >= 3 && d.Roams(p.Last()));
        Issue("district-block", d.Map.People[route.Last()].Id, "road/market-street");
        var request = d.Network.Requests.Single();
        var chain = request.Chain;
        int actor = request.Actor;
        Require(chain.SequenceEqual(route), "The game chose a different relay");
        w.OpenArr("chain");
        foreach (int i in chain) w.Str(d.Map.People[i].Name);
        w.EndArr().OpenArr("orderUs");
        foreach (long time in orderTimes) w.Num(time);
        w.EndArr();
        ticks.Until(game, () => request.Heard == 1);
        Require(request.Stage == CitizenStage.Calling && d.Network.AskedBy[actor] == null, "Actor heard too soon");
        Require(d.Network.AskedBy[chain[1]] == d.Map.People[first].Name, "First handoff lost");
        var resumed = SaveAndResume(w, inputs, game, file);
        var restoredRequest = resumed.District.Network.Requests.Single();
        Require(restoredRequest.Stage == CitizenStage.Calling && restoredRequest.Heard == 1, "Resume skipped a handoff");
        ticks.Until(game, () => request.Stage == CitizenStage.Acting);
        int began = game.Tick;
        Require(d.Network.HoldsRoad(request.Site), "Market Street never closed");
        Require(d.Network.AskedBy[actor] == d.Map.People[chain[chain.Length - 2]].Name, "Wrong resident credited");
        Require(d.Network.KnowsCell[first] && chain.Skip(1).All(i => !d.Network.KnowsCell[i]), "Cell identity leaked");
        ticks.Until(game, () => d.Network.Completed == 1);
        w.Prop("roadHeldTicks", game.Tick - began).Prop("actorKnowsCell", d.Network.KnowsCell[actor]);
        Require(!d.Network.HoldsRoad(request.Site), "Market Street did not reopen");
        ticks.Until(game, () => !d.Network.Away(actor));
        game.Finish();
        resumed.RunTo(game.Tick);
        resumed.Finish();
        Require(resumed.ClosingHash() == game.ClosingHash() && resumed.District.Network.Completed == 1 &&
            !resumed.District.Network.Away(actor), "Resumed game diverged");
        Outcome(w, game, ticks);
    }

    static Game SaveAndResume(JWriter w, Engine.Inputs inputs, Game game, string file)
    {
        long start = Stopwatch.GetTimestamp();
        // The live Unity save includes a closing checkpoint without ending the live game.
        var checkpoints = game.Checkpoints;
        bool add = checkpoints.Count == 0 || checkpoints[checkpoints.Count - 1].tick != game.Tick;
        ulong closing = game.ClosingHash();
        if (add) checkpoints.Add((game.Tick, closing));
        try { File.WriteAllText(file, Script.Write(game, inputs.Hash) + "\n"); }
        finally { if (add) checkpoints.RemoveAt(checkpoints.Count - 1); }
        w.Prop("saveAtTick", game.Tick).Prop("saveUs", Elapsed(start));
        start = Stopwatch.GetTimestamp();
        var saved = Script.Parse(File.ReadAllText(file));
        var resumed = Engine.Play(inputs, saved.Start, saved.Orders, saved.Until);
        w.Prop("resumeUs", Elapsed(start)).Prop("saveHash", Hash.Hex(closing));
        string mismatch = saved.Verify(resumed, inputs.Hash);
        Require(mismatch == "" && resumed.ClosingHash() == closing, "Invalid save replay " + mismatch);
        return resumed;
    }

    static void Witness(JWriter w, Engine.Inputs inputs, string goldenHash)
    {
        // Obtain the timed inputs from the shipped scenario, then replay them through the ordinary order API.
        var reference = Scenarios.Run(inputs, Scenarios.Find("N48")).G;
        var script = Script.Parse(Script.Write(reference, inputs.Hash));
        var game = Engine.New(inputs, script.Start);
        var ticks = new Ticks();
        foreach (var order in script.Orders)
        {
            ticks.Until(game, () => game.Tick == order.Tick);
            game.Issue(order); // Refused orders also belong to the original session.
        }
        ticks.Until(game, () => game.Tick == script.Until);
        game.Finish();
        var landed = game.Reps.Where(r => r.Phase == "landed" && r.P != null).Select(r => r.By).Distinct().ToArray();
        Require(game.Alert == 3 && landed.Length > 0 && game.KnownFaces.Count > 0, "Missing witness consequences");
        Require(Hash.Hex(game.ClosingHash()) == goldenHash && script.Verify(game, inputs.Hash) == "",
            "Handover diverged from its shipped reference");
        w.Prop("alert", game.Alert).Prop("civilianReportersLanded", landed.Length)
            .Prop("recognisedFaces", game.KnownFaces.Count).Prop("responseUnits", game.Units.Count);
        Outcome(w, game, ticks);
    }
}
