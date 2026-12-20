-ifndef(RESOLVER_HRL).
-define(RESOLVER_HRL, true).

-doc """
Describes the kind and details of an error encountered while resolving
labels.
""".
-type resolve_error_kind() ::
    {duplicate_label, Ident :: binary()}
    | {undefined_label, Ident :: binary()}
    | {unsupported_ix, Mnemonic :: binary()}.

-record(resolve_error, {
    kind :: resolve_error_kind(),
    line :: pos_integer()
}).

-doc """
Represents an error encountered while resolving labels, containing a
kind and line number.
""".
-type resolve_error() :: #resolve_error{}.

-endif.
