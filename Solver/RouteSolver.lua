-- Forever Quest Planner: the Roadbook solver (specs/004-solver-rewrite), in pure Lua: no game API, so the
-- test bench (tools/bench.lua) and the tests run it as the game does. Its modules are tables of
-- ns.RouteSolver, one per file of Solver/, their functions called through their table. This file makes the
-- namespace and the context of a computation.

local _, ns = ...

local RouteSolver = {}

-- The context of a computation: what the caller gives (clock, pause between frames, seed of the random
-- numbers, limits) and what the computation counts. Never shared by two computations.
local Context = {}

-- opts: clock() in seconds, pause() called after each evaluation, seed, maxTime (s), maxEvals.
function Context.New(opts)
  return { clock = opts.clock, pause = opts.pause, seed = opts.seed, maxTime = opts.maxTime,
    maxEvals = opts.maxEvals, t0 = opts.clock(), evals = 0 }
end

-- The limit is reached: evaluations or elapsed time.
function Context.Out(ctx)
  return ctx.evals >= ctx.maxEvals or ctx.clock() - ctx.t0 >= ctx.maxTime
end

-- One evaluation more; the caller may pause there (a frame of the game).
function Context.Count(ctx)
  ctx.evals = ctx.evals + 1
  ctx.pause()
end

-- A random integer in 1..n (Park-Miller, the former solver's).
function Context.Random(ctx, n)
  ctx.seed = (ctx.seed * 16807) % 2147483647
  return ctx.seed % n + 1
end

RouteSolver.Context = Context

-- Shared with the next files.
ns.RouteSolver = RouteSolver
