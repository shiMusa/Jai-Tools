#import "Basic";

Debug :: ($value: bool, $msg: string = "") -> Scope #expand {
    scope :: #scope_make(null);
    DEBUG :: value;
    #if msg != "" DEBUG_HEAD :: msg;
    else          DEBUG_HEAD :: #procedure_name();
    #scope_bind(scope)(DEBUG, DEBUG_HEAD);
    return,macro_constant scope;
}

debugln :: inline (msg: string, args: ..Any, $print_head:=true, caller := #scope_caller) #expand {
    #if caller.DEBUG {
        #if print_head print("% | ", caller.DEBUG_HEAD);
        print(msg, ..args);
        print("\n");
    }
}

debugln :: inline (arg: Any, $print_head:=true, caller := #scope_caller) #expand {
    #if caller.DEBUG {
        #if print_head print("% | ", caller.DEBUG_HEAD);
        print("%\n", arg);
    }
}

debug :: inline (msg: string, args: ..Any, $print_head:=true, caller := #scope_caller) #expand {
    #if caller.DEBUG {
        #if print_head print("% | ", caller.DEBUG_HEAD);
        print(msg, ..args);
    }
}