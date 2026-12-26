-module(resolver).
-export([
    resolve/1,
    collect/3,
    substitute/3,
    format_error_kind/1
]).

-moduledoc """
Resolves labels in AVR instructions.
""".

-include("resolver.hrl").
-include("parser.hrl").

-doc """
Replaces labels in instruction operands with their corresponding offsets.

Returns the updated instructions and the labels on success, or an error on
failure.
""".
-spec resolve([ix() | label()]) -> {ok, [ix() | label()]} | {error, resolve_error()}.
resolve(Program) ->
    maybe
        {ok, Labels} ?= collect(Program, 0, #{}),
        substitute(Program, Labels, [])
    end.

-doc """
Compute offsets for all encountered labels.

Duplicate labels and or mnemonics cause an error.

Returns the collected label identifiers with their corresponding
offsets on success, or the first encountered error.
""".
-spec collect([ix() | label()], non_neg_integer(), Labels) ->
    {ok, Labels} | {error, resolve_error()}
when
    Labels :: #{binary() => non_neg_integer()}.
collect([], _, Labels) ->
    {ok, Labels};
collect([#label{name = Ident, line = Line} | Program], Offset, Labels) ->
    case Labels of
        #{Ident := _} ->
            Error = #resolve_error{
                kind = {duplicate_label, Ident},
                line = Line
            },
            {error, Error};
        _ ->
            collect(Program, Offset, Labels#{Ident => Offset})
    end;
collect([#ix{mnemonic = Mnemonic, line = Line} | Program], Offset, Labels) ->
    case maps:find(Mnemonic, encoder:ixs()) of
        error ->
            Error = #resolve_error{
                kind = {unsupported_ix, Mnemonic},
                line = Line
            },
            {error, Error};
        {ok, #{size := WordCount}} ->
            collect(Program, Offset + WordCount, Labels)
    end.

-doc """
Replaces labels in instruction operands with offsets from the given
table. The labels produced by the parser are ignored.
""".
-spec substitute([ix() | label()], Labels, [ix() | label()]) ->
    {ok, [ix() | label()]} | {error, resolve_error()}
when
    Labels :: #{binary() => non_neg_integer()}.
substitute([], _, Acc) ->
    {ok, lists:reverse(Acc)};
substitute([#ix{operands = Operands0, line = Line} = Ix0 | Rest], Labels, Acc) ->
    case substitute_operands(Operands0, Labels, []) of
        {ok, Operands1} ->
            Ix1 = Ix0#ix{operands = Operands1},
            substitute(Rest, Labels, [Ix1 | Acc]);
        {error, Kind} ->
            Error = #resolve_error{kind = Kind, line = Line},
            {error, Error}
    end;
substitute([#label{} = Label | Rest], Labels, Acc) ->
    substitute(Rest, Labels, [Label | Acc]).

-spec substitute_operands([operand()], Labels, [operand()]) ->
    {ok, [operand()]} | {error, resolve_error_kind()}
when
    Labels :: #{binary() => non_neg_integer()}.
substitute_operands([], _, Acc) ->
    {ok, lists:reverse(Acc)};
substitute_operands([{label, Ident} | Rest], Labels, Acc) ->
    case Labels of
        #{Ident := Offset} ->
            substitute_operands(Rest, Labels, [{int, Offset} | Acc]);
        _ ->
            {error, {undefined_label, Ident}}
    end;
substitute_operands([Operand | Rest], Labels, Acc) ->
    substitute_operands(Rest, Labels, [Operand | Acc]).

-doc """
Describes the kind of error encounterd while resolving labels.
""".
-spec format_error_kind(resolve_error_kind()) -> io_lib:chars().
format_error_kind({duplicate_label, Ident}) ->
    io_lib:format("duplicate label '~ts'", [Ident]);
format_error_kind({undefined_label, Ident}) ->
    io_lib:format("undefined label '~ts'", [Ident]);
format_error_kind({unsupported_ix, Mnemonic}) ->
    io_lib:format("unsupported instruction '~ts'", [Mnemonic]).
