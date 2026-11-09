-ifndef(PARSER_HRL).
-define(PARSER_HRL, true).

-include("lexer.hrl").

-record(ix, {
    mnemonic :: binary(),
    operands :: [operand()],
    line :: pos_integer()
}).

-type operand() :: {register, non_neg_integer()} | {label, binary()} | {int, integer()}.

-type ix() :: #ix{}.

-record(label, {
    name :: binary(),
    line :: pos_integer()
}).

-type label() :: #label{}.

-record(parse_error, {
    kind :: parse_error_kind(),
    %% Sometimes there's no token to take the position from.
    line :: pos_integer() | undefined
}).

-type parse_error_kind() :: expected_label_or_ix
    | unexpected_end_of_input
    | {expected_comma, Got :: token_kind()}
    | {expected_operand, Got :: token_kind()}.

-type parse_error() :: #parse_error{}.

-type ast() :: [ix() | label()].

-endif.
