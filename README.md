# Jai-Tools

Mixed bag of useful tools and functions for [Jai](https://github.com/BSVino/JaiKit).

## Usage

Import individual modules directly:
```jai
#import, file "path/to/Jai-Tools/array.jai";
```

Or import everything at once via the module aggregator:
```jai
JaiTools :: #import, file "path/to/Jai-Tools/module.jai";
```

---

## Modules

### Core Utilities

| File | Description |
|------|-------------|
| [`module.jai`](module.jai) | Aggregator that re-exports all modules under short names (`Debug`, `Array`, `Math`, `Graph`, etc.) |
| [`debug.jai`](debug.jai) | Compile-time debug logging. `Debug($value)` creates a scope with a `DEBUG` constant; `debugln`/`debug` print only when enabled. |
| [`println.jai`](println.jai) | `println` convenience wrappers and `bit_string` for binary formatting. |
| [`console.jai`](console.jai) | ANSI console colors — named foreground colors, RGB foreground/background, and `color_text` helpers. |
| [`perf.jai`](perf.jai) | Lightweight profiling. `Perf($enabled)` scope with `perf_start`/`perf_end`/`perf_report` collects timing stats (avg, std, min, max, median). |

### Arrays & Containers

| File | Description |
|------|-------------|
| [`array.jai`](array.jai) | Array helpers: `NewResizableArray`, `TempNewArray`, `inverse_permutation`, `array_permute`, `array_fill`, `array_equal`, `minmax`, `array_reverse`, `array_copy`. |
| [`array_sorted.jai`](array_sorted.jai) | `SortedArray(T)` — a resizable array that stays sorted. Binary search `find` with closest-match modes, `insert` (optional unique), `remove_by_index`. |
| [`holy_array.jai`](holy_array.jai) | `HolyArray(T, N)` — fixed-capacity array with O(1) removal via a free-list and occupancy bitfield. Also `ResizableHolyArray(T)` — dynamically growing variant. |
| [`bitfield.jai`](bitfield.jai) | Bit field types: `BitField(N)` (compile-time size), `BitField_Heap` (runtime size, heap-allocated), `ResizableBitField` (growable). Supports `[]` indexing, `for` iteration, bitwise ops (`&`, `\|`, `^`, `~`), plus `BitFieldTrait` for generic programming. |
| [`min_max_heap.jai`](min_max_heap.jai) | `MMH(T)` — min-max heap providing O(1) access to both minimum and maximum. `append`, `pop_min`, `pop_max`, `remove_at`, `min`, `max`. |

### Math & Vectors

| File | Description |
|------|-------------|
| [`math.jai`](math.jai) | `round_to`/`floor_to` with target type, `interpolate`, `interpolate_linear` (piecewise linear on sorted data), `Stats(T)` with `stats()` for min/max/avg/std/median. |
| [`veci.jai`](veci.jai) | Integer vectors: `Vec2i`, `Vec4i` with arithmetic operators, grid iteration (`for` over rows/cols), and float vector aliases (`Vec2`, `Vec3`, `Vec4`, `Mat4`). Includes `color4`/`color_u8` for RGBA packing and `norm_1`/`norm_2`/`norm_l`. |
| [`vect.jai`](vect.jai) | Generic `Vec2T(T)` — type-parametric 2D vector with arithmetic operators and norms. `Vec2d` alias for `float64`. |

### Graphs & Pathfinding

| File | Description |
|------|-------------|
| [`graph.jai`](graph.jai) | Dependency graph utilities: `topological_sort`, `execution_graph` (Kahn's algorithm for parallel execution layers), `circular_dependencies` (Tarjan's SCC), `graph_permute`, `graph_flatten`, `print_graph` (ASCII rendering), `print_execution_graph_mermaid`. |
| [`pathfinding.jai`](pathfinding.jai) | `a_star` — generic A* search using the min-max heap. Bring your own heuristic, weight, and neighbors functions. |

### Concurrency

| File | Description |
|------|-------------|
| [`parallel_for.jai`](parallel_for.jai) | Parallel iteration over arrays using thread groups. Variants: `parallel_for` (per-element), `parallel_for_chunked` (batch elements per work item), with optional shared `global` context. Also `parallel_for_init`/`parallel_for_raw`/`parallel_for_stop` for manual thread group management. Uses `Flat_Pool` for work-item allocation. |

---

## Tests

The [`tests/`](tests/) folder contains test and demo files:

| File | Description |
|------|-------------|
| [`tests/test_graph.jai`](tests/test_graph.jai) | Tests for `circular_dependencies` and `execution_graph` (cycles, diamonds, chains, deep graphs). |
| [`tests/test_min_max_heap.jai`](tests/test_min_max_heap.jai) | Demo/test for min-max heap push/pop operations. |
| [`tests/test_pathfinding.jai`](tests/test_pathfinding.jai) | A* demo on a random 32x32 grid with obstacles, renders the path as ASCII. |
| [`tests/test_perf.jai`](tests/test_perf.jai) | Minimal demo of the `Perf` profiling module. |
| [`tests/test_parallel_for.jai`](tests/test_parallel_for.jai) | Comprehensive tests for all `parallel_for` variants (basic, indexed, global context, chunked, remainder handling, empty/single-element edge cases, raw API). |

## Experiments

The [`experiments/`](experiments/) folder contains exploratory code for Jai traits and compile-time features:

| File | Description |
|------|-------------|
| `experiments/traits.jai` | Trait experiments |
| `experiments/trait_names.jai` | Trait naming experiments |
| `experiments/bitfield_trait.jai` | Bitfield trait experiments |
| `experiments/const_fct.jai` | Compile-time function experiments |
