#import "Basic";
#import "System";
#import "Thread";
#import "Flat_Pool";


// ---------------------------------------------------------------------------
// parallel_for — parallel iteration over arrays using Thread_Group.
//
// Public API:
//   parallel_for(elements, proc)                    — proc: (*T) -> () or (*T, int) -> ()
//   parallel_for(elements, *global, proc)           — proc: (*T, *G) -> () or (*T, int, *G) -> ()
//   parallel_for_chunked(elements, chunksize, proc) — same proc signatures
//   parallel_for_chunked(elements, *global, chunksize, proc)
//
// Manual/reusable thread group:
//   parallel_for_init()                             — returns *Thread_Group, Allocator
//   parallel_for_raw(group, allocator, chunk_size, elements, proc)
//   parallel_for_raw(group, allocator, chunk_size, elements, *global, proc)
//   parallel_for_stop(group, allocator)
// ---------------------------------------------------------------------------


#scope_file

// Work item for per-element parallelism.
ParallelForWork :: struct(T: Type, G: Type, proc: (*T, int, *G) -> ()) {
    data:   *T;
    index:  int;
    global: *G;
}

// Work item for chunked parallelism.
ParallelForChunkedWork :: struct(T: Type, G: Type, proc: (*T, int, *G) -> ()) {
    data:   []T;
    index:  int;   // starting index of this chunk within the original array
    global: *G;
}

// Create a Flat_Pool-backed allocator for work-item allocations.
make_pool_allocator :: (pool: *Flat_Pool) -> Allocator {
    return .{proc = flat_pool_allocator_proc, data = pool};
}

// Wait until all submitted work items have completed.
wait_for_completion :: (group: *Thread_Group, work_count: int, $logging: bool) {
    work_remaining := work_count;
    while work_remaining > 0 {
        results := get_completed_work(group);
        work_remaining -= results.count;
        if work_remaining > 0 && results.count == 0 {
            sleep_milliseconds(1);  // avoid busy-spinning when no progress was made
        }
    }
    #if logging print("all % work items completed\n", work_count);
}

// Typed core: instantiates a worker proc specialized to the work item type.
// Handles both per-element and chunked modes, with or without a global context.
run_parallel_typed :: (
    elements: []$T,
    global: *$G,
    $proc: (*T, int, *G) -> (),
    $chunked: bool,
    chunksize: int,
    $logging: bool
) {
    num_threads := get_number_of_processors(.ALL_LOGICAL);
    if num_threads < 1 num_threads = 1;
    #if logging print("initializing % threads\n", num_threads);

    #if chunked {
        Work :: ParallelForChunkedWork(T, G, proc);
    } else {
        Work :: ParallelForWork(T, G, proc);
    }

    worker :: (group: *Thread_Group, thread: *Thread, work: *void) -> Thread_Continue_Status {
        wk := cast(*Work) work;
        #if chunked {
            for *wk.data {
                wk.proc(it, wk.index + it_index, wk.global);
            }
        } else {
            wk.proc(wk.data, wk.index, wk.global);
        }
        return .CONTINUE;
    }

    thread_group: Thread_Group;
    init(*thread_group, num_threads, worker, group_name = "parallel_for");
    thread_group.logging = false;
    start(*thread_group);

    pool: Flat_Pool;
    defer fini(*pool);
    allocator := make_pool_allocator(*pool);

    work_count: int;

    #if chunked {
        assert(chunksize > 0, "chunksize must be positive.");
        // Ceiling division: ensures the remainder chunk is not dropped.
        n_chunks := (elements.count + chunksize - 1) / chunksize;
        #if logging print("generating % chunks (size %) for % elements\n", n_chunks, chunksize, elements.count);
        for 0..n_chunks-1 {
            start_index := it * chunksize;
            size := min(chunksize, elements.count - start_index);
            work := New(Work,, allocator);
            work.data   = array_view(elements, start_index, size);
            work.index  = start_index;
            work.global = global;
            add_work(*thread_group, work);
        }
        work_count = n_chunks;
    } else {
        #if logging print("adding % work items\n", elements.count);
        for *elements {
            work := New(Work,, allocator);
            work.data   = it;
            work.index  = it_index;
            work.global = global;
            add_work(*thread_group, work);
        }
        work_count = elements.count;
    }

    wait_for_completion(*thread_group, work_count, logging);

    shutdown(*thread_group);
    #if logging print("Done!\n");
}

// Work item for the raw/manual API — type-erased proc pointer.
RawParallelForWork :: struct {
    data: *void;
    proc: (*void) -> ();
}

#scope_export

// ---------------------------------------------------------------------------
// parallel_for — per-element parallelism
// ---------------------------------------------------------------------------

parallel_for :: inline (elements: []$T, $proc: (*T) -> (), $logging: bool = false) {
    wrapper :: inline (x: *T, ix: int, g: *void) { proc(x); }
    run_parallel_typed(elements, null, wrapper, chunked=false, chunksize=0, logging=logging);
}

parallel_for :: inline (elements: []$T, $proc: (*T, int) -> (), $logging: bool = false) {
    wrapper :: inline (x: *T, ix: int, g: *void) { proc(x, ix); }
    run_parallel_typed(elements, null, wrapper, chunked=false, chunksize=0, logging=logging);
}

parallel_for :: inline (elements: []$T, global: *$G, $proc: (*T, *G) -> (), $logging: bool = false) {
    wrapper :: inline (x: *T, ix: int, g: *G) { proc(x, g); }
    run_parallel_typed(elements, global, wrapper, chunked=false, chunksize=0, logging=logging);
}

parallel_for :: inline (elements: []$T, global: *$G, $proc: (*T, int, *G) -> (), $logging: bool = false) {
    run_parallel_typed(elements, global, proc, chunked=false, chunksize=0, logging=logging);
}

// ---------------------------------------------------------------------------
// parallel_for_chunked — chunked parallelism (each work item handles a
// contiguous range of elements, reducing scheduling overhead)
// ---------------------------------------------------------------------------

parallel_for_chunked :: inline (elements: []$T, chunksize: int, $proc: (*T) -> (), $logging: bool = false) {
    wrapper :: inline (x: *T, ix: int, g: *void) { proc(x); }
    run_parallel_typed(elements, null, wrapper, chunked=true, chunksize=chunksize, logging=logging);
}

parallel_for_chunked :: inline (elements: []$T, chunksize: int, $proc: (*T, int) -> (), $logging: bool = false) {
    wrapper :: inline (x: *T, ix: int, g: *void) { proc(x, ix); }
    run_parallel_typed(elements, null, wrapper, chunked=true, chunksize=chunksize, logging=logging);
}

parallel_for_chunked :: inline (elements: []$T, global: *$G, chunksize: int, $proc: (*T, *G) -> (), $logging: bool = false) {
    wrapper :: inline (x: *T, ix: int, g: *G) { proc(x, g); }
    run_parallel_typed(elements, global, wrapper, chunked=true, chunksize=chunksize, logging=logging);
}

parallel_for_chunked :: inline (elements: []$T, global: *$G, chunksize: int, $proc: (*T, int, *G) -> (), $logging: bool = false) {
    run_parallel_typed(elements, global, proc, chunked=true, chunksize=chunksize, logging=logging);
}

// ---------------------------------------------------------------------------
// Manual thread group management — for reusing a thread group across
// multiple parallel_for invocations (avoids repeated init/shutdown cost).
// ---------------------------------------------------------------------------

parallel_for_init :: ($logging := false) -> *Thread_Group, Allocator {
    num_threads := get_number_of_processors(.ALL_LOGICAL);
    if num_threads < 1 num_threads = 1;
    #if logging print("initializing % threads\n", num_threads);

    worker :: (group: *Thread_Group, thread: *Thread, work: *void) -> Thread_Continue_Status {
        wk := cast(*RawParallelForWork) work;
        wk.proc(wk.data);
        return .CONTINUE;
    }

    thread_group := New(Thread_Group);
    init(thread_group, num_threads, worker, group_name = "parallel_for");
    thread_group.logging = false;
    start(thread_group);

    pool := New(Flat_Pool);
    allocator := make_pool_allocator(pool);

    return thread_group, allocator;
}

parallel_for_raw :: (thread_group: *Thread_Group, pool_allocator: Allocator, $chunk_size: int, elements: []$T, $proc: (*T, int) -> (), $logging := false) {
    assert(chunk_size > 0, "chunk_size must be positive.");

    Work :: struct {
        data:   []T;
        cursor: int;
    }

    p :: (work: *void) {
        wk := cast(*Work) work;
        for *wk.data {
            proc(it, wk.cursor + it_index);
        }
    }

    cursor := 0;
    n_chunks := 0;
    while cursor < elements.count {
        size := min(chunk_size, elements.count - cursor);

        work_data := New(Work,, pool_allocator);
        work_data.data   = array_view(elements, cursor, size);
        work_data.cursor = cursor;

        work := New(RawParallelForWork,, pool_allocator);
        work.data = work_data;
        work.proc = p;

        add_work(thread_group, work);
        n_chunks += 1;
        cursor += size;
    }

    #if logging print("% chunks submitted to thread group.\n", n_chunks);
    wait_for_completion(thread_group, n_chunks, logging);

    // Reclaim the pool memory for the next batch of work.
    reset(cast(*Flat_Pool) pool_allocator.data);
}

parallel_for_raw :: (thread_group: *Thread_Group, pool_allocator: Allocator, $chunk_size: int, elements: []$T, global: *$G, $proc: (*T, int, *G) -> (), $logging := false) {
    assert(chunk_size > 0, "chunk_size must be positive.");

    Work :: struct {
        data:   []T;
        cursor: int;
        global: *G;
    }

    p :: (work: *void) {
        wk := cast(*Work) work;
        for *wk.data {
            proc(it, wk.cursor + it_index, wk.global);
        }
    }

    cursor := 0;
    n_chunks := 0;
    while cursor < elements.count {
        size := min(chunk_size, elements.count - cursor);

        work_data := New(Work,, pool_allocator);
        work_data.data   = array_view(elements, cursor, size);
        work_data.cursor = cursor;
        work_data.global = global;

        work := New(RawParallelForWork,, pool_allocator);
        work.data = work_data;
        work.proc = p;

        add_work(thread_group, work);
        n_chunks += 1;
        cursor += size;
    }

    #if logging print("% chunks submitted to thread group.\n", n_chunks);
    wait_for_completion(thread_group, n_chunks, logging);

    reset(cast(*Flat_Pool) pool_allocator.data);
}

parallel_for_stop :: (thread_group: *Thread_Group, pool_allocator: Allocator) {
    shutdown(thread_group);
    fini(cast(*Flat_Pool) pool_allocator.data);
    free(thread_group);
    free(pool_allocator.data);
}
