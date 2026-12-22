#import "Basic";
#import "Sort";
#import,file "debug.jai";
#import,file "array.jai";
#import,file "println.jai";
#import,file "console.jai";




print_graph :: (graph: [][]int, $with_layers:=false) {
    using Debug(false);
    N := graph.count;
    debugln("N = %", N);
    debugln(graph);

    #if with_layers {
        layers := execution_layers(graph);
        layer_idx := 0;
        debugln("layers = %", layers);
    }

    rows := NewArray(N, []string);
    for *rows {
        it.* = NewArray(N, string);
        array_fill(it.*, "  ");
        it.*[it_index] = ""; //"██";//╲";

        #if with_layers {
            layer := layers[layer_idx];
            if it_index > layer[layer.count-1] {
                layer_idx += 1;
            }
            if layer_idx % 2 == 1 
                it.*[it_index] = "";
        }
    }


    wires := NewArray(N, []int);
    for 0..N-1 wires[it] = NewArray(N, int);
    defer {
        for 0..N-1 array_free(wires[it]);
        array_free(wires);
    }

    LR :: 1 << 0;
    TD :: 1 << 1;
    TR :: 1 << 2;
    LD :: 1 << 3;

    debugln("wires: %", wires);

    for node, i: graph {
        for dep: node {
            if dep > i {
                for c: i+1..dep-1 wires[i][c] |= LR;
                wires[i][dep] |= LD;
                for r: i+1..dep-1 wires[r][dep] |= TD;
            } else {
                for r: dep+1..i-1 wires[r][dep] |= TD;  
                wires[i][dep] |= TR;
                for c: dep+1..i-1 wires[i][c] |= LR;
            }
        }
    }

    wire_to_glyph :: (r: int, c: int) -> string #expand {
        if c > r { // top right triangle
            if wires[r][c] == { // LR, LD, TD
                case LR;           return "──";
                case TD;           return " │";
                case LD;           return "─╮"; // "─┐";
                case LR | TD;      return "─│";
                case LR | LD;      return "─┬";
                case TD | LD;      return "─┤";
                case LR | TD | LD; return "─┤";
            }
        } else { // bottom left triangle
            if wires[r][c] == { // LR, TR, TD
                case LR;           return "──";
                case TD;           return "│ ";
                case TR;           return "╰─"; // "└─";
                case LR | TD;      return "│─";
                case LR | TR;      return "┴─";
                case TD | TR;      return "├─";
                case LR | TD | TR; return "├─";
            }
        }
        return "  ";
    }

    for r: 0..N-1 for c: 0..N-1 {
        if r == c continue;
        rows[r][c] = wire_to_glyph(r, c);
    }

    for row: rows {
        for c: row print(c);
        print("\n");
    }
}

print_execution_graph_mermaid :: (graph: [][]int) {
    using Debug(false);
    exec_graph := execution_graph(graph);
    flattened := graph_flatten(exec_graph);
    exec_sorted_graph := graph_permute(graph_copy(graph), flattened);

    is_initial_layer := true;
    last_layer_index := 0;
    layer_index := 0;
    println("flowchart RL");
    println("subgraph L0");
    for node, i: exec_sorted_graph {
        if node.count == 0 {
            println(i);
            last_layer_index = i;
            continue;
        }
        if is_initial_layer {
            is_initial_layer = false;
            layer_index += 1;
            println("end");
            println("subgraph L%", layer_index);
        }

        for dep, j: node {
            if dep > last_layer_index {
                println("end");
                layer_index += 1;
                println("subgraph L%", layer_index);
                last_layer_index = i-1;
                break;
            }
        }
        for dep: node 
            println("%-->%", i, dep);
    }
    println("end");
}




graph_permute :: (graph: [][]int, order: []int) -> [][]int {
    assert(graph.count == order.count, "graph dimension % and order dimension % don't match.", graph.count, order.count);
    inv_ord := inverse_permutation(order);
    sorted_graph := array_permute(graph, order);
    for sorted_graph for *dep: it 
        dep.* = inv_ord[dep.*];
    return sorted_graph;
}

graph_copy :: (graph: [][]int) -> [][]int {
    res := NewArray(graph.count, []int);
    for *res it.* = array_copy(graph[it_index]);
    return res;
}

graph_flatten :: (graph: [][]int) -> []int {
    sum := 0;
    for graph sum += it.count;

    res := NewArray(sum, int);
    indx := 0;
    for graph for val: it {
        res[indx] = val;
        indx += 1;
    }

    return res;
}




topological_sort :: (dependency_graph: [][]int) -> []int {
    using Debug(false);
    first := 0;
    for dependency_graph if it.count == 0 { first = it_index; break; }

    order : [..]int;
    array_reserve(*order, dependency_graph.count);
    visited := NewArray(dependency_graph.count, bool);
    defer array_free(visited);

    for i: 0..dependency_graph.count-1 {
        ii := i;
        if i == 0    then ii = first;
        if i == first then ii = 0;

        _topo_sort(dependency_graph, ii, *order, visited);
    }

    return order;
}

#scope_file
_topo_sort :: (graph: [][]int, index: int, order: *[..]int, visited: []bool) {
    using Debug(false);

    debugln("index %", index);
    debugln("order %", order.*);
    debugln("visited %", visited);

    if visited[index] return;
    visited[index] = true;

    for link: graph[index]
        _topo_sort(graph, link, order, visited);

    array_add(order, index);
}

#scope_export

// Groups the nodes of a dependency graph into execution levels: level 0
// contains all nodes without dependencies, and every other level contains
// the nodes whose dependencies all lie in earlier levels. Nodes within one
// level are independent of each other and can be executed in parallel.
//
// Uses Kahn's algorithm with indegree counters, which runs in O(N + E) time
// and O(N + E) memory, where N is the number of nodes and E the number of
// dependency edges.
//
// The input is assumed to be acyclic. If $test_for_cycles is true (the
// default) and the graph does contain a cycle, the function reports the
// circular dependencies and asserts. With $test_for_cycles = false no check
// is performed, and nodes in or downstream of a cycle are silently omitted
// from the result.
//
// The caller owns the returned arrays.
execution_graph :: (dependency_graph: [][]int, $test_for_cycles := true) -> [][]int {
    using Debug(false);
    N := dependency_graph.count;

    // nodes within a level are ordered by descending index, matching the
    // previous implementation, which scanned the nodes in reverse
    by_index :: (a: int, b: int) -> s64 { return b - a; }

    // indegree[v] = number of not-yet-resolved dependencies of v
    indegree := NewArray(N, int);
    defer array_free(indegree);
    for deps, v: dependency_graph indegree[v] = deps.count;

    // reverse edges: dependents[d] lists the nodes that depend on d,
    // so resolving d decrements their indegree
    dependents := NewArray(N, [..]int);
    defer {
        for *dependents array_free(it.*);
        array_free(dependents);
    }
    for deps, v: dependency_graph {
        for dep: deps array_add(*dependents[dep], v);
    }

    res : [..][]int;
    level : [..]int;
    for v: 0..N-1 if indegree[v] == 0 array_add(*level, v);
    num_collected := level.count;

    while level.count > 0 {
        // keep the nodes within a level ordered by descending index
        quick_sort(level, by_index);
        array_add(*res, level);

        next_level : [..]int;
        for v: level {
            for w: dependents[v] {
                indegree[w] -= 1;
                if indegree[w] == 0 array_add(*next_level, w);
            }
        }
        level = next_level;
        num_collected += level.count;
    }

    #if test_for_cycles {
        // Kahn's algorithm stalls exactly when the graph contains a cycle
        if num_collected < N {
            circles := circular_dependencies(dependency_graph);
            assert(false, "execution_graph: dependency graph contains circular dependencies: %", circles);
        }
    }

    result : [][]int = res;
    return result;
}


execution_layers :: (execution_graph: [][]int) -> [][]int {
    layers : [..][..]int;
    current_layer := array_add(*layers);
    last_index := 0;
    initial_layer := true;

    for node, i: execution_graph {
        // nodes with no dependencies
        if node.count == 0 {
            array_add(current_layer, cast(int)i);
            last_index = i;
            continue;
        }

        // not initial layer anymore, so make new layer
        if initial_layer {
            current_layer = array_add(*layers);
            initial_layer = false;
        }

        // check if node only depends on previous layer
        for dep, j: node {
            if dep > last_index { // depends on current layer
                last_index = i-1;
                current_layer = array_add(*layers);
                array_add(current_layer, i);
                continue i;
            }
        }

        array_add(current_layer, i);
    }

    res := NewArray(layers.count, []int);
    for layers res[it_index] = cast,force([]int)it;
    return res;
}



// Returns the circular dependencies of a dependency graph: one slice of node
// indices per group of nodes that depend on each other, directly or
// transitively. A single node forms a circle only when it lists itself as a
// dependency.
//
// Uses Tarjan's strongly connected components algorithm: a single
// depth-first search that finds all strongly connected components in
// O(N + E) time and O(N) additional memory, where N is the number of nodes
// and E the number of dependency edges. The search is iterative (explicit
// stacks instead of recursion), so arbitrarily deep graphs cannot overflow
// the call stack.
//
// Reference: "Tarjan's strongly connected components algorithm", Wikipedia:
// https://en.wikipedia.org/wiki/Tarjan%27s_strongly_connected_components_algorithm
//
// The caller owns the returned arrays.
circular_dependencies :: (graph: [][]int) -> [][]int {
    using Debug(false);
    N := graph.count;
    circles : [..][]int;

    // DFS state; indices[v] == -1 means v has not been visited yet
    indices  := NewArray(N, int);
    lowlink  := NewArray(N, int);
    on_stack := NewArray(N, bool);
    defer {
        array_free(indices);
        array_free(lowlink);
        array_free(on_stack);
    }
    array_fill(indices, -1);

    Frame :: struct {
        node: int;
        next_child: int; // index of the next dependency of `node` to visit
        started: bool;    // whether `node` has been assigned a DFS index yet
    }
    call_stack : [..]Frame; // DFS call stack, replaces recursion
    defer array_free(call_stack);
    stack : [..]int;        // Tarjan's stack of nodes in the current component
    defer array_free(stack);

    dfs_index := 0;

    for root: 0..N-1 {
        if indices[root] != -1 continue;

        array_add(*call_stack, Frame.{node = root});

        while call_stack.count > 0 {
            frame := *call_stack[call_stack.count - 1];
            v := frame.node;

            if !frame.started {
                frame.started = true;
                indices[v] = dfs_index;
                lowlink[v] = dfs_index;
                dfs_index += 1;
                array_add(*stack, v);
                on_stack[v] = true;
            }

            if frame.next_child < graph[v].count {
                w := graph[v][frame.next_child];
                frame.next_child += 1;

                if indices[w] == -1 {
                    // visit w before continuing with v's remaining dependencies
                    array_add(*call_stack, Frame.{node = w});
                } else if on_stack[w] {
                    lowlink[v] = min(lowlink[v], indices[w]);
                }
            } else {
                // all dependencies of v are visited, so v is finished
                pop(*call_stack);

                if call_stack.count > 0 {
                    parent := call_stack[call_stack.count - 1].node;
                    lowlink[parent] = min(lowlink[parent], lowlink[v]);
                }

                if lowlink[v] == indices[v] {
                    // v is the root of a strongly connected component;
                    // everything above it on the stack belongs to the same circle
                    circle : [..]int;
                    while true {
                        w := pop(*stack);
                        on_stack[w] = false;
                        array_add(*circle, w);
                        if w == v break;
                    }

                    keep := circle.count > 1;
                    if !keep {
                        // a lone node only forms a circle when it depends on itself
                        for dep: graph[v] {
                            if dep == v {
                                keep = true;
                                break;
                            }
                        }
                    }

                    if keep {
                        array_add(*circles, circle);
                    } else {
                        array_free(circle);
                    }
                }
            }
        }
    }

    result : [][]int = circles;
    return result;
}