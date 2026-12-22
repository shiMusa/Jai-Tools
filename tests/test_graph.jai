#import "Basic";
#import,file "../graph.jai";


test_failures := 0;

test_check :: (name: string, condition: bool) {
    if condition {
        print("PASS: %\n", name);
    } else {
        print("FAIL: %\n", name);
        test_failures += 1;
    }
}

// order-independent comparison of a circle against the expected members
same_members :: (circle: []int, expected: []int) -> bool {
    if circle.count != expected.count return false;
    for e: expected {
        found := false;
        for c: circle {
            if c == e {
                found = true;
                break;
            }
        }
        if !found return false;
    }
    return true;
}

contains_circle :: (circles: [][]int, expected: []int) -> bool {
    for circle: circles {
        if same_members(circle, expected) return true;
    }
    return false;
}

slice_equal :: (a: []int, b: []int) -> bool {
    if a.count != b.count return false;
    for a if it != b[it_index] return false;
    return true;
}

// checks the defining property of execution levels: every node appears in
// exactly one level, and every dependency of a node lies in an earlier level
levels_valid :: (graph: [][]int, levels: [][]int) -> bool {
    N := graph.count;
    level_of := NewArray(N, int);
    defer array_free(level_of);
    for *level_of it.* = -1;

    for lev, k: levels {
        for v: lev {
            if v < 0 || v >= N return false;
            if level_of[v] != -1 return false; // node in two levels
            level_of[v] = k;
        }
    }
    for v: 0..N-1 if level_of[v] == -1 return false; // node missing

    for deps, v: graph {
        for dep: deps {
            if level_of[dep] >= level_of[v] return false; // dependency not in an earlier level
        }
    }
    return true;
}


main :: () {
    // acyclic chain: 0 -> 1 -> 2
    {
        graph : [3][]int;
        graph[0] = .[1];
        graph[1] = .[2];
        circles := circular_dependencies(graph);
        test_check("acyclic chain has no circles", circles.count == 0);
    }

    // simple two-cycle: 0 <-> 1
    {
        graph : [3][]int;
        graph[0] = .[1];
        graph[1] = .[0];
        circles := circular_dependencies(graph);
        test_check("two-cycle finds exactly one circle", circles.count == 1);
        test_check("two-cycle circle is {0, 1}", contains_circle(circles, .[0, 1]));
    }

    // cycle with a tail: 0 -> 1 -> 2 -> 0, and 3 -> 0 (3 depends on the cycle but is not part of it)
    {
        graph : [4][]int;
        graph[0] = .[1];
        graph[1] = .[2];
        graph[2] = .[0];
        graph[3] = .[0];
        circles := circular_dependencies(graph);
        test_check("cycle with tail finds exactly one circle", circles.count == 1);
        test_check("cycle with tail circle is {0, 1, 2}", contains_circle(circles, .[0, 1, 2]));
    }

    // back edge into the middle of a chain: 0 -> 1 -> 2 -> 3 -> 4 -> 1
    {
        graph : [5][]int;
        graph[0] = .[1];
        graph[1] = .[2];
        graph[2] = .[3];
        graph[3] = .[4];
        graph[4] = .[1];
        circles := circular_dependencies(graph);
        test_check("back edge finds exactly one circle", circles.count == 1);
        test_check("back edge circle is {1, 2, 3, 4}", contains_circle(circles, .[1, 2, 3, 4]));
    }

    // self-dependency: 0 -> 0
    {
        graph : [2][]int;
        graph[0] = .[0];
        circles := circular_dependencies(graph);
        test_check("self-dependency finds exactly one circle", circles.count == 1);
        test_check("self-dependency circle is {0}", contains_circle(circles, .[0]));
    }

    // two disjoint cycles: {0, 1} and {2, 3, 4}
    {
        graph : [5][]int;
        graph[0] = .[1];
        graph[1] = .[0];
        graph[2] = .[3];
        graph[3] = .[4];
        graph[4] = .[2];
        circles := circular_dependencies(graph);
        test_check("two disjoint cycles finds two circles", circles.count == 2);
        test_check("first disjoint circle is {0, 1}", contains_circle(circles, .[0, 1]));
        test_check("second disjoint circle is {2, 3, 4}", contains_circle(circles, .[2, 3, 4]));
    }

    // acyclic diamond with multiple paths: 0 -> 1 -> 3, 0 -> 2 -> 3
    {
        graph : [4][]int;
        graph[0] = .[1, 2];
        graph[1] = .[3];
        graph[2] = .[3];
        circles := circular_dependencies(graph);
        test_check("acyclic diamond has no circles", circles.count == 0);
    }

    // empty graph
    {
        graph : [0][]int;
        circles := circular_dependencies(graph);
        test_check("empty graph has no circles", circles.count == 0);
    }

    // deep graph: a chain of 100000 nodes whose last node depends on the first,
    // forming one big circle; exercises the iterative (non-recursive) search
    {
        N :: 100000;
        graph := NewArray(N, []int);
        defer {
            for graph array_free(it);
            array_free(graph);
        }
        for i: 0..N-1 {
            graph[i] = NewArray(1, int);
            graph[i][0] = (i + 1) % N;
        }

        circles := circular_dependencies(graph);
        test_check("deep cycle finds exactly one circle", circles.count == 1);
        test_check("deep cycle contains all nodes", circles.count == 1 && circles[0].count == N);
    }

    // execution_graph: layered graph, nodes 0 and 5 have no dependencies
    // (levels list their nodes in descending index order, like the previous implementation)
    {
        graph : [6][]int;
        graph[1] = .[0];
        graph[2] = .[0];
        graph[3] = .[1, 2];
        graph[4] = .[3];

        levels := execution_graph(graph);
        test_check("execution_graph produces 4 levels", levels.count == 4);
        test_check("execution_graph level 0 is {5, 0}", levels.count > 0 && slice_equal(levels[0], .[5, 0]));
        test_check("execution_graph level 1 is {2, 1}", levels.count > 1 && slice_equal(levels[1], .[2, 1]));
        test_check("execution_graph level 2 is {3}", levels.count > 2 && slice_equal(levels[2], .[3]));
        test_check("execution_graph level 3 is {4}", levels.count > 3 && slice_equal(levels[3], .[4]));
        test_check("execution_graph levels are valid", levels_valid(graph, levels));
    }

    // execution_graph: diamond, 0 -> 1 -> 3 and 0 -> 2 -> 3
    {
        graph : [4][]int;
        graph[1] = .[0];
        graph[2] = .[0];
        graph[3] = .[1, 2];

        levels := execution_graph(graph);
        test_check("execution_graph diamond produces 3 levels", levels.count == 3);
        test_check("execution_graph diamond level 1 is {2, 1}", levels.count > 1 && slice_equal(levels[1], .[2, 1]));
        test_check("execution_graph diamond levels are valid", levels_valid(graph, levels));
    }

    // execution_graph: chain, each node depends on its predecessor
    {
        graph : [4][]int;
        graph[1] = .[0];
        graph[2] = .[1];
        graph[3] = .[2];

        levels := execution_graph(graph);
        test_check("execution_graph chain produces 4 levels", levels.count == 4);
        test_check("execution_graph chain levels are valid", levels_valid(graph, levels));
    }

    // execution_graph: empty graph and single node
    {
        graph : [0][]int;
        levels := execution_graph(graph);
        test_check("execution_graph of empty graph has no levels", levels.count == 0);
    }
    {
        graph : [1][]int;
        levels := execution_graph(graph);
        test_check("execution_graph of single node has one level", levels.count == 1 && slice_equal(levels[0], .[0]));
    }

    if test_failures == 0 {
        print("All tests passed.\n");
    } else {
        print("% test(s) failed.\n", test_failures);
    }
}
