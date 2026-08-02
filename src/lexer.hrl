-ifndef(LEXER_HRL).
-define(LEXER_HRL, true).

-record(token, {
    kind :: token_kind(),
    lexeme :: binary() | undefined,
    line :: pos_integer()
}).

-type token_kind() :: comma | newline | ident | int | illegal.

-type token() :: #token{}.

-endif.
