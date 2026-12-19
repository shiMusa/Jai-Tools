#module_parameters(PERF_MASTER_ENABLED := true);
#import "Basic";
#import "Hash_Table";
#import "Math";
#import "Sort";
#import,file "array.jai";

#scope_file

_perf_data : Table(string, [..]float64);

#scope_export


Perf :: ($enabled: bool, $id: string = "", caller := #scope_caller) -> Scope #expand {
	scope :: #scope_make(null);
	PERF :: enabled && PERF_MASTER_ENABLED;
	#if id != "" PERF_HEAD :: id;
	else         PERF_HEAD :: #procedure_name();
	#scope_bind(scope)(PERF, PERF_HEAD);

	#if PERF {
		perf_times : [..]Apollo_Time;
		#scope_bind(scope)(perf_times);
		defer,scope(caller) array_free(perf_times);
	}
	return,macro_constant scope;
}

perf_start :: (caller := #scope_caller) #expand {
	#if caller.PERF {
		array_add(*caller.perf_times, current_time_monotonic());
	}
}

perf_end :: ($id: string = "", caller := #scope_caller) #expand {
	#if caller.PERF {
		now := current_time_monotonic();
		start := caller.perf_times[caller.perf_times.count-1];
		caller.perf_times.count -= 1;

		diff := to_float64_seconds(now-start);

		table_id := sprint("%-%", caller.PERF_HEAD, id);

		record := table_find_pointer(*_perf_data, table_id);
		if record == null {
			rec : [..]float64;
			record = table_add(*_perf_data, table_id, rec);
		} else {
			free(table_id);
		}
		array_add(record, diff);
	}
}

perf_report :: (caller := #scope_caller) -> string #expand {
	#if caller.PERF {
		builder : String_Builder;

		for value, key: _perf_data {

			tot : float64 = 0.0;
			avg : float64 = 0.0;
			err : float64 = 0.0;
			
			for value tot += it;
			avg = tot/value.count;

			for value err += (it - avg)*(it - avg);
			if value.count > 1 err = sqrt(err/(value.count-1));

			mi, ma := minmax(value);

			print_to_builder(*builder, "% : % datapoints\n", key, value.count);
			print_to_builder(*builder, "    total : % s\n", tot);
			print_to_builder(*builder, "    avg : % s +- % s\n", avg, err);
			print_to_builder(*builder, "    min : % s, max : % s\n", mi, ma);

			value_of :: inline (a: float64) -> float64 {
				return a;
			}
			quick_sort(value, value_of);

			median := value[value.count/2];
			print_to_builder(*builder, "    median : % s\n", median);
		}

		return builder_to_string(*builder);
	} else return "";
}