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

-record(parse_error, {
    kind :: parse_error_kind(),
    line :: pos_integer()
}).

-type parse_error_kind() :: {expected, [token_kind()], token_kind()}.

-type parse_error() :: #parse_error{}.

-endif.
