#import "Basic";
#import "Atomics";
#import,file "../parallel_for.jai";


test_failures := 0;

test_check :: (name: string, condition: bool) {
    if condition {
        print("PASS: %\n", name);
    } else {
        print("FAIL: %\n", name);
        test_failures += 1;
    }
}


main :: () {
    print("=== parallel_for tests ===\n\n");

    test_parallel_for_basic();
    test_parallel_for_with_index();
    test_parallel_for_with_global();
    test_parallel_for_with_global_and_index();
    test_parallel_for_chunked_basic();
    test_parallel_for_chunked_with_index();
    test_parallel_for_chunked_with_global();
    test_parallel_for_chunked_remainder();
    test_parallel_for_empty();
    test_parallel_for_single_element();
    test_parallel_for_raw_api();
    test_parallel_for_raw_api_with_global();

    print("\n=== Results ===\n");
    if test_failures == 0 {
        print("All tests passed.\n");
    } else {
        print("% test(s) failed.\n", test_failures);
    }
}


// ---------------------------------------------------------------------------
// Test: parallel_for with (*T) -> () — square each element in place
// ---------------------------------------------------------------------------

test_parallel_for_basic :: () {
    print("--- test_parallel_for_basic ---\n");

    N :: 1000;
    data := NewArray(N, int);
    defer array_free(data);

    for *data it.* = it_index;

    parallel_for(data, (x: *int) { x.* = x.* * x.*; });

    ok := true;
    for data {
        expected := it_index * it_index;
        if it != expected { ok = false; break; }
    }
    test_check("parallel_for (*T)->() squares all elements", ok);
}


// ---------------------------------------------------------------------------
// Test: parallel_for with (*T, int) -> () — write index into each element
// ---------------------------------------------------------------------------

test_parallel_for_with_index :: () {
    print("--- test_parallel_for_with_index ---\n");

    N :: 500;
    data := NewArray(N, int);
    defer array_free(data);

    parallel_for(data, (x: *int, i: int) { x.* = i * 2; });

    ok := true;
    for data {
        if it != it_index * 2 { ok = false; break; }
    }
    test_check("parallel_for (*T,int)->() writes correct indices", ok);
}


// ---------------------------------------------------------------------------
// Test: parallel_for with global context — atomic counter
// ---------------------------------------------------------------------------

test_parallel_for_with_global :: () {
    print("--- test_parallel_for_with_global ---\n");

    N :: 1000;
    data := NewArray(N, int);
    defer array_free(data);

    Counter :: struct {
        count: s64;
    }
    counter: Counter;
    atomic_store(*counter.count, 0);

    parallel_for(data, *counter, (x: *int, c: *Counter) {
        x.* = 42;
        atomic_add(*c.count, 1);
    });

    ok := true;
    for data if it != 42 { ok = false; break; }
    test_check("parallel_for with global sets all values", ok);
    test_check("parallel_for with global atomic counter == N",
        atomic_load(*counter.count) == cast(s64) N);
}


// ---------------------------------------------------------------------------
// Test: parallel_for with global and index
// ---------------------------------------------------------------------------

test_parallel_for_with_global_and_index :: () {
    print("--- test_parallel_for_with_global_and_index ---\n");

    N :: 256;
    data := NewArray(N, int);
    defer array_free(data);

    Ctx :: struct {
        multiplier: int;
        sum: s64;
    }
    ctx: Ctx;
    ctx.multiplier = 3;
    atomic_store(*ctx.sum, 0);

    parallel_for(data, *ctx, (x: *int, i: int, c: *Ctx) {
        x.* = i * c.multiplier;
        atomic_add(*c.sum, cast(s64) x.*);
    });

    ok := true;
    expected_sum: s64 = 0;
    for data {
        if it != it_index * 3 { ok = false; break; }
        expected_sum += cast(s64) it;
    }
    test_check("parallel_for with global+index writes correct values", ok);
    test_check("parallel_for with global+index atomic sum correct",
        atomic_load(*ctx.sum) == expected_sum);
}


// ---------------------------------------------------------------------------
// Test: parallel_for_chunked basic
// ---------------------------------------------------------------------------

test_parallel_for_chunked_basic :: () {
    print("--- test_parallel_for_chunked_basic ---\n");

    N :: 1000;
    data := NewArray(N, int);
    defer array_free(data);

    for *data it.* = it_index + 1;

    parallel_for_chunked(data, 64, (x: *int) { x.* += 100; });

    ok := true;
    for data {
        if it != it_index + 1 + 100 { ok = false; break; }
    }
    test_check("parallel_for_chunked (*T)->() processes all elements", ok);
}


// ---------------------------------------------------------------------------
// Test: parallel_for_chunked with index
// ---------------------------------------------------------------------------

test_parallel_for_chunked_with_index :: () {
    print("--- test_parallel_for_chunked_with_index ---\n");

    N :: 500;
    data := NewArray(N, int);
    defer array_free(data);

    parallel_for_chunked(data, 32, (x: *int, i: int) { x.* = i; });

    ok := true;
    for data {
        if it != it_index { ok = false; break; }
    }
    test_check("parallel_for_chunked (*T,int)->() writes correct indices", ok);
}


// ---------------------------------------------------------------------------
// Test: parallel_for_chunked with global
// ---------------------------------------------------------------------------

test_parallel_for_chunked_with_global :: () {
    print("--- test_parallel_for_chunked_with_global ---\n");

    N :: 800;
    data := NewArray(N, int);
    defer array_free(data);

    Ctx :: struct {
        offset: int;
        chunks_processed: s64;
    }
    ctx: Ctx;
    ctx.offset = 7;
    atomic_store(*ctx.chunks_processed, 0);

    parallel_for_chunked(data, *ctx, 100, (x: *int, i: int, c: *Ctx) {
        x.* = i + c.offset;
    });

    ok := true;
    for data {
        if it != it_index + 7 { ok = false; break; }
    }
    test_check("parallel_for_chunked with global writes correct values", ok);
}


// ---------------------------------------------------------------------------
// Test: chunked with remainder — array size not divisible by chunksize.
// The old implementation had a bug here (dropped the last partial chunk).
// ---------------------------------------------------------------------------

test_parallel_for_chunked_remainder :: () {
    print("--- test_parallel_for_chunked_remainder ---\n");

    // 1000 / 64 = 15 chunks of 64 = 960, remainder 40.
    // Old code: n_chunks = 1000/64 = 15, last chunk rest = 1000%64 = 40.
    // But old loop was `for 0..n_chunks-1` which is 0..14 = 15 iterations,
    // and the `rest` logic was wrong for non-last chunks.
    N :: 1000;
    chunk :: 64;
    data := NewArray(N, int);
    defer array_free(data);

    for *data it.* = -1;

    parallel_for_chunked(data, chunk, (x: *int, i: int) { x.* = i; });

    ok := true;
    for data {
        if it != it_index { ok = false; print("  mismatch at %: got %\n", it_index, it); break; }
    }
    test_check("parallel_for_chunked handles remainder chunk correctly", ok);
}


// ---------------------------------------------------------------------------
// Test: empty array — should complete without errors or calling proc
// ---------------------------------------------------------------------------

test_parallel_for_empty :: () {
    print("--- test_parallel_for_empty ---\n");

    data: [0] int;

    // These should complete without crashing or hanging.
    parallel_for(data, (x: *int) { x.* = 1; });
    test_check("parallel_for on empty array completes", true);

    parallel_for_chunked(data, 16, (x: *int) { x.* = 1; });
    test_check("parallel_for_chunked on empty array completes", true);
}


// ---------------------------------------------------------------------------
// Test: single element
// ---------------------------------------------------------------------------

test_parallel_for_single_element :: () {
    print("--- test_parallel_for_single_element ---\n");

    data := NewArray(1, int);
    defer array_free(data);
    data[0] = 5;

    parallel_for(data, (x: *int) { x.* *= 2; });
    test_check("parallel_for single element", data[0] == 10);

    data[0] = 5;
    parallel_for_chunked(data, 16, (x: *int) { x.* += 1; });
    test_check("parallel_for_chunked single element (chunk > size)", data[0] == 6);
}


// ---------------------------------------------------------------------------
// Test: manual/raw API — reusable thread group
// ---------------------------------------------------------------------------

test_parallel_for_raw_api :: () {
    print("--- test_parallel_for_raw_api ---\n");

    group, allocator := parallel_for_init();

    N :: 500;
    data := NewArray(N, int);
    defer array_free(data);

    // First batch
    for *data it.* = it_index;
    parallel_for_raw(group, allocator, chunk_size=64, data, (x: *int, i: int) { x.* = i * 10; });

    ok := true;
    for data if it != it_index * 10 { ok = false; break; }
    test_check("parallel_for_raw first batch", ok);

    // Second batch — same thread group, pool was reset
    parallel_for_raw(group, allocator, chunk_size=64, data, (x: *int, i: int) { x.* = i + 1; });

    ok = true;
    for data if it != it_index + 1 { ok = false; break; }
    test_check("parallel_for_raw second batch (pool reuse)", ok);

    parallel_for_stop(group, allocator);
}


// ---------------------------------------------------------------------------
// Test: raw API with global context
// ---------------------------------------------------------------------------

test_parallel_for_raw_api_with_global :: () {
    print("--- test_parallel_for_raw_api_with_global ---\n");

    group, allocator := parallel_for_init();

    N :: 300;
    data := NewArray(N, int);
    defer array_free(data);

    Ctx :: struct {
        factor: int;
        total: s64;
    }
    ctx: Ctx;
    ctx.factor = 5;
    atomic_store(*ctx.total, 0);

    parallel_for_raw(group, allocator, chunk_size=32, data, *ctx, (x: *int, i: int, c: *Ctx) {
        x.* = i * c.factor;
        atomic_add(*c.total, 1);
    });

    ok := true;
    for data if it != it_index * 5 { ok = false; break; }
    test_check("parallel_for_raw with global writes correct values", ok);
    test_check("parallel_for_raw with global processed all elements",
        atomic_load(*ctx.total) == cast(s64) N);

    parallel_for_stop(group, allocator);
}
