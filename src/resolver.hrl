-ifndef(RESOLVER_HRL).
-define(RESOLVER_HRL, true).

-record(resolve_error, {
    kind :: resolve_error_kind()
}).

-type resolve_error() :: #resolve_error{}.

-type resolve_error_kind() :: {duplicate_label, binary()}
    | {undefined_label, binary()}
    | {unsupported_mnemonic, binary()}.

-endif.
