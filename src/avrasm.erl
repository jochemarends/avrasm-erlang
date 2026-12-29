-module(avrasm).
-export([
    main/1,
    usage/0,
    assemble/1
]).

-export_type([error/0]).

-include("parser.hrl").
-include("resolver.hrl").
-include("encoder.hrl").

main(Args) ->
    maybe
        {ok, Inputs, Opts} ?= parse_args(Args),
        ok ?= if
            is_map_key(help, Opts) ->
                io:format("~s~n", [usage()]);
            true ->
                maybe
                    [InputFileName] ?= Inputs,
                    Defaults = #{output => filename:rootname(InputFileName) ++ ".bin"},
                    OutputFileName = maps:get(output, maps:merge(Defaults, Opts)),
                    assemble_file(InputFileName, OutputFileName)
                else
                    [] ->
                        {error, no_input};
                    [_, _ | _] ->
                        {error, too_many_inputs}
                end
        end
    else
        {error, Reason} ->
            io:format("~s~n", [format_error(Reason)])
    end.

usage() ->
    """
    Usage: avrasm [options] <input.S>
    
    Options:
        -o --output <file> Write output to <file> (default: base input file name + .bin)
        -h --help          Show this message and exit
    """.

-doc """
Represents either an error caused by an incorrect combination of arguments
being passed to the CLI or an error that occurred while assembling AVR assembly
source code.
""".
-type error() ::
    usage_error() |
    {file:filename(), assemble_error()}
    | {failed_reading_file, file:filename()}
    | {failed_writing_file, file:filename()}.

-spec format_error(error()) -> io_lib:chars().
% usage errors
format_error({missing_value, Option}) ->
        io_lib:format("usage error: missing value for option '~s'", [Option]);
format_error({unknown_option, Option}) ->
        io_lib:format("usage error: unknown option '~s'", [Option]);
format_error(too_many_inputs) ->
        "usage error: too many inputs";
format_error(no_input) ->
        "usage error: no input was given";
% IO errors
format_error({failed_reading_file, FileName}) ->
        io_lib:format("failed to read from '~s'", [FileName]);
format_error({failed_writing_file, FileName}) ->
        io_lib:format("failed to write to '~s'", [FileName]);
% assemble errors
format_error({FileName, #lex_error{kind = Kind, line = Line}}) ->
        io_lib:format("~s:~B: ~s", [FileName, Line, lexer:format_error_kind(Kind)]);
format_error({FileName, #parse_error{kind = Kind, line = Line}}) ->
        io_lib:format("~s:~B: ~s", [FileName, Line, parser:format_error_kind(Kind)]);
format_error({FileName, #resolve_error{kind = Kind, line = Line}}) ->
        io_lib:format("~s:~B: ~s", [FileName, Line, resolver:format_error_kind(Kind)]);
format_error({FileName, #encode_error{kind = Kind, line = Line}}) ->
        io_lib:format("~s:~B: ~s", [FileName, Line, encoder:format_error_kind(Kind)]).

-spec assemble_file(file:filename()) -> {ok, binary()} | {error, error()}.
assemble_file(FileName) ->
    case file:read_file(FileName) of
        {ok, Bin} ->
            case assemble(Bin) of
                {ok, _} = Result ->
                    Result;
                {error, Reason} ->
                    {error, {FileName, Reason}}
                end;
        {error, _} ->
            Reason = {failed_reading_file, FileName},
            {error, Reason}
    end.

-spec assemble_file(file:filename(), file:filename()) -> ok | {error, error()}.
assemble_file(Input, Output) ->
    maybe
        {ok, Bin} ?= assemble_file(Input),
        case file:write_file(Output, Bin) of
            ok ->
                ok;
            {error, _} ->
                Reason = {failed_writing_file, Output},
                {error, Reason}
        end
    end.

-doc """
Represents the options being passed to the CLI.
""".
-type options() :: #{
    help => true,
    output => string()
}.

-doc """
Represents an argument given to the CLI, which is either an option or a
'regular' argument.
""".
-type arg() :: option() | Regular :: string().

-doc """
Represents a passed CLI option.
""".
-type option() ::
    help
    | {output, string()}.

-doc """
Represents errors that are caused by an incorrect combination of arguments
being passed to the CLI.
""".
-type usage_error() ::
    {missing_value, Option :: string()}
    | {unknown_option, Option :: string()}
    | too_many_inputs
    | no_input.

-doc """
Interpret a sequence of strings as command line arguments.
""".
-spec parse_args([string()]) -> {ok, Inputs :: [string()], options()} | {error, usage_error()}.
parse_args(Args) ->
    maybe
        {ok, Parsed} ?= parse_args(Args, []),
        collect_args(Parsed)
    end.

-spec parse_args([string()], [arg()]) -> {ok, [arg()]} | {error, usage_error()}.
parse_args([], Acc) ->
    {ok, lists:reverse(Acc)};
parse_args(Args, Acc) ->
    maybe
        {ok, Arg, Rest} ?= parse_arg(Args),
        parse_args(Rest, [Arg | Acc])
    end.

-spec parse_arg([string()]) -> {ok, arg(), Rest :: [string()]} | {error, usage_error()}.
parse_arg(["--help" | Rest]) ->
    {ok, help, Rest};
parse_arg(["-h" | Rest]) ->
    parse_arg(["--help" | Rest]);
parse_arg(["--output", F | Rest]) ->
    {ok, {output, F}, Rest};
parse_arg(["-o", F | Rest]) ->
    {ok, {output, F}, Rest};
parse_arg([Option]) when Option =:= "--output"; Option =:= "-o" ->
    {error, {missing_value, Option}};
parse_arg([[$- | _] = Option | _]) ->
    {error, {unknown_option, Option}};
parse_arg([Arg | Rest]) ->
    {ok, Arg, Rest}.

-doc """
Interpret a string as a command line argument.
""".
-spec collect_args([arg()]) -> {ok, Inputs :: [string()], options()} | {error, usage_error()}.
collect_args(Args) ->
    {Inputs, Options} = lists:partition(fun is_list/1, Args),
    {ok, Inputs, collect_options(Options, #{})}.

-spec collect_options([option()], options()) -> options().
collect_options([], Acc) ->
    Acc;
collect_options([help | Rest], Acc) ->
    collect_options(Rest, Acc#{help => true});
collect_options([{output, Output} | Rest], Acc) ->
    collect_options(Rest, Acc#{output => Output}).

-doc """
Represents any error that can occur while assembling AVR assembly source code.
""".
-type assemble_error() :: lex_error() | parse_error() | resolve_error() | encode_error().

-doc """
Converts AVR assembly source code into its corresponding machine code.

Returns the encoded instructions as `binary`, using little-endian byte order
when encoding each word of an instruction.
""".
-spec assemble(binary()) -> {ok, binary()} | {error, assemble_error()}.
assemble(Input) ->
    maybe
        {ok, Tokens} ?= lexer:lex(Input),
        {ok, Stmts} ?= parser:parse_tokens(Tokens),
        {ok, Ixs} ?= resolver:resolve(Stmts),
        encoder:encode_ixs(Ixs, little)
    end.

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

assemble_test() ->
    ?assertEqual(
        {ok, <<0:16>>},
        assemble(~"nop\n")
    ),
    ?assertEqual(
        {ok, <<2#0000110000000000:16/little>>},
        assemble(~"add r0, r0\n")
    ),
    ?assertEqual(
        {ok, <<0:16, 2#1001010000001100:16/little, 1:16/little>>},
        assemble(~"nop\nfoo:\njmp foo")
    ).

-endif.
