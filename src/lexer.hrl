-ifndef(LEXER_HRL).
-define(LEXER_HRL, true).

-record(token, {
    kind :: token_kind(),
    lexeme :: binary() | undefined,
    line :: pos_integer()
}).

-type directive() :: word.

-type token_kind() :: comma | newline | ident | int | colon
    | {directive, directive()}.

-type token() :: #token{}.

-record(lex_error, {
    kind :: lex_error_kind(),
    line :: pos_integer()
}).

-type lex_error() :: #lex_error{}.

-type lex_error_kind() ::
    {illegal_char, binary()}
    | {unknown_directive, binary()}
    | {expected, directive | ident, Found :: binary()}.

-endif.
