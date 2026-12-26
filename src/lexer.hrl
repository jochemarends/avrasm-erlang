-ifndef(LEXER_HRL).
-define(LEXER_HRL, true).

-record(token, {
    kind :: token_kind(),
    lexeme :: binary() | undefined,
    line :: pos_integer()
}).

-doc """
Represents a lexical token containing its kind, lexeme and line number.
""".
-type token() :: #token{}.

-doc """
Represents a directive.
""".
-type directive() :: word.

-doc """
Describes the kind of a lexical token.
""".
-type token_kind() ::
    comma
    | newline
    | ident
    | int
    | colon
    | {directive, directive()}.

-doc """
Describes the kind and details of a lexical error. 
""".
-type lex_error_kind() ::
    {illegal_char, binary()}
    | {unknown_directive, binary()}
    | {expected, directive | ident, Found :: binary()}.

-record(lex_error, {
    kind :: lex_error_kind(),
    line :: pos_integer()
}).

-doc """
Represents a lexical error containing its kind and line number.
""".
-type lex_error() :: #lex_error{}.

-endif.
