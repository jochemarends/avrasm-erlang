-module(resolver).
-export([resolve/1]).

-include("resolver.hrl").
-include("parser.hrl").

-spec resolve(ast()) -> {ok, ast()} | {error, resolve_error()}.
resolve(Ast) ->
    maybe
        {ok, Labels} ?= collect(Ast, 0, #{}),
        {ok, substitude(Ast, Labels, [])}
    end.

-type labels() :: #{binary() => non_neg_integer()}.

-spec collect(ast(), non_neg_integer(), labels()) -> {ok, labels()} | {error, resolve_error()}.
collect([], _, Labels) ->
    {ok, Labels};

collect([#label{name = Name} | Ast], Offset, Labels) ->
    case Labels of
        #{Name := _} ->
            {error, #resolve_error{kind = {duplicate_label, Name}}};
        _ ->
            collect(Ast, Offset, Labels#{Name => Offset})
    end;

collect([#ix{mnemonic = Mnemonic} | Ast], Offset, Labels) ->
    case encoder:ix_size(Mnemonic) of
        error ->
            {error, #resolve_error{kind = {unsupported_mnemonic, Mnemonic}}};
        Words ->
            collect(Ast, Offset + Words, Labels)
    end.

-spec substitude(ast(), labels(), [ix()]) -> ast().
substitude([], _Labels, Ixs) ->
    lists:reverse(Ixs);

substitude([#ix{operands = Operands} = Ix | Ast], Labels, Ixs) ->
    ResolvedOperands = lists:map(fun
        ({label, Name}) ->
            case Labels of
                #{Name := Offset} ->
                    {int, Offset};
                _ ->
                    {error, #resolve_error{kind = {undefined_label, Name}}}
            end;
        (Operand) -> Operand
    end, Operands),
    ResolvedIx = Ix#ix{operands = ResolvedOperands},
    substitude(Ast, Labels, [ResolvedIx | Ixs]);

substitude([_Label | Ast], Labels, Ixs) ->
    substitude(Ast, Labels, Ixs).
