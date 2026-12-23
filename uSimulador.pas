unit uSimulador;

interface

uses
  System.SysUtils, System.Classes, System.Math, System.Generics.Collections, uModelos;

type
  TSimulador = class
  private
    FProdutos: TList<TProdutoEstoque>;
    FEstrategia: TEstrategiaEstoque;
    function ProdutoDisponivel(P: TProdutoEstoque): Boolean;
    procedure PrepararPesos;
    function SortearProduto(ABloqueados: TStrings): TProdutoEstoque;
    function GerarQuantidade(P: TProdutoEstoque; ALimiteValor: Double): Double;
    function GerarCompra(AValorAlvo, AValorMaximo: Double): TObjectList<TItemCupom>;
    function AjustarCompra(AItens: TObjectList<TItemCupom>; AValorAlvo: Double): Double;
    procedure IncorporarCompra(ADestino: TObjectList<TCupom>; const AForma: string;
      ACompra: TObjectList<TItemCupom>; ATotal: Double);
  public
    constructor Create(AProdutos: TList<TProdutoEstoque>; AEstrategia: TEstrategiaEstoque);
    function Gerar(ACredito, ADebito, APix: Double; AQuantidade: Integer;
      ACupons: TObjectList<TCupom>; out AResumo: TResumoSimulacao;
      out AErro: string): Boolean;
  end;

function FormatarCupomTexto(const ACupom: TCupom): string;
function MontarTextoCompleto(ACupons: TObjectList<TCupom>;
  const AResumo: TResumoSimulacao): string;
function ExportarCuponsJSON(ACupons: TObjectList<TCupom>): string;
procedure SalvarTextoUTF8(const ACaminho, ATexto: string);

implementation

const
  MAX_ITENS_POR_CUPOM = 6;
  MAX_TENTATIVAS_COMPRA = 80;
  TOLERANCIA_MINIMA = 0.90;
  TOLERANCIA_MAXIMA = 1.10;
  VALOR_MINIMO_CUPOM = 20.0;
  MAX_POR_CUPOM = 800.0;
  MEDIA_MAXIMA_POR_CUPOM = 800.0;
  MAX_FATOR_AJUSTE = 200.0;

type
  TFormaInfo = record
    Nome: string;
    SaldoInicial: Double;
    QtdCupons: Integer;
    SaldoRestante: Double;
  end;

function SomaItens(AItens: TObjectList<TItemCupom>): Double;
var
  I: Integer;
  S: Double;
begin
  S := 0;
  for I := 0 to AItens.Count - 1 do
    S := S + AItens[I].ValorTotal;
  Result := Arredondar2(S);
end;

function PadDireita(const S: string; ALargura: Integer): string;
begin
  if Length(S) >= ALargura then
    Result := S
  else
    Result := S + StringOfChar(' ', ALargura - Length(S));
end;

function PadEsquerda(const S: string; ALargura: Integer): string;
begin
  if Length(S) >= ALargura then
    Result := S
  else
    Result := StringOfChar(' ', ALargura - Length(S)) + S;
end;

{ TSimulador }

constructor TSimulador.Create(AProdutos: TList<TProdutoEstoque>;
  AEstrategia: TEstrategiaEstoque);
begin
  inherited Create;
  FProdutos := AProdutos;
  FEstrategia := AEstrategia;
end;

function TSimulador.ProdutoDisponivel(P: TProdutoEstoque): Boolean;
begin
  Result := False;
  if (P = nil) or (not P.Incluido) or (not P.TemPreco) then
    Exit;
  if P.Unidade = 'KG' then
    Result := P.EstoqueRemanescente >= 0.001
  else
    Result := P.EstoqueRemanescente >= 1.0 - 0.000001;
end;

procedure TSimulador.PrepararPesos;
var
  I: Integer;
  P: TProdutoEstoque;
  TotalValor, Share: Double;
begin
  TotalValor := 0;
  for I := 0 to FProdutos.Count - 1 do
  begin
    P := FProdutos[I];
    P.PesoSimulacao := 0;
    if P.Incluido and P.EstoquePositivo and P.TemPreco then
      TotalValor := TotalValor + P.EstoqueInicial * P.PrecoEfetivo;
  end;
  if TotalValor <= 0 then
    Exit;

  for I := 0 to FProdutos.Count - 1 do
  begin
    P := FProdutos[I];
    if P.Incluido and P.EstoquePositivo and P.TemPreco then
    begin
      if FEstrategia = eeAleatorio then
        P.PesoSimulacao := 1.0
      else
      begin
        Share := (P.EstoqueInicial * P.PrecoEfetivo) / TotalValor;
        if Share <= 0 then
          P.PesoSimulacao := 0
        else
        begin
          case FEstrategia of
            eeEquilibrado: P.PesoSimulacao := Share;
            eeExcesso: P.PesoSimulacao := Power(Share, 1.6);
            eeConcentrado: P.PesoSimulacao := Power(Share, 2.4);
          else
            P.PesoSimulacao := Share;
          end;
        end;
      end;
    end;
  end;
end;

function TSimulador.SortearProduto(ABloqueados: TStrings): TProdutoEstoque;
var
  I: Integer;
  P, Ultimo: TProdutoEstoque;
  Total, R, Acum: Double;
begin
  Result := nil;
  Total := 0;
  Ultimo := nil;
  for I := 0 to FProdutos.Count - 1 do
  begin
    P := FProdutos[I];
    if (P.PesoSimulacao > 0) and ProdutoDisponivel(P) and
      (ABloqueados.IndexOf(P.Codigo) < 0) then
    begin
      Total := Total + P.PesoSimulacao;
      Ultimo := P;
    end;
  end;
  if (Ultimo = nil) or (Total <= 0) then
    Exit;

  R := Random * Total;
  Acum := 0;
  for I := 0 to FProdutos.Count - 1 do
  begin
    P := FProdutos[I];
    if (P.PesoSimulacao > 0) and ProdutoDisponivel(P) and
      (ABloqueados.IndexOf(P.Codigo) < 0) then
    begin
      Acum := Acum + P.PesoSimulacao;
      if R <= Acum then
      begin
        Result := P;
        Exit;
      end;
    end;
  end;
  Result := Ultimo;
end;

function TSimulador.GerarQuantidade(P: TProdutoEstoque; ALimiteValor: Double): Double;
var
  MaxQ, MinQ, Q: Double;
  MaxLim, Disp, PorValor, Lim: Integer;
begin
  Result := 0;
  if (ALimiteValor <= 0.0001) or (P = nil) or (P.PrecoEfetivo <= 0) then
    Exit;

  if P.Unidade = 'KG' then
  begin
    MaxQ := 3.0;
    if P.EstoqueRemanescente < MaxQ then
      MaxQ := P.EstoqueRemanescente;
    if ALimiteValor / P.PrecoEfetivo < MaxQ then
      MaxQ := ALimiteValor / P.PrecoEfetivo;
    if MaxQ < 0.005 then
      Exit;

    MinQ := 0.1;
    if MinQ > MaxQ then
      MinQ := MaxQ;
    Q := Arredondar3(MinQ + Random * (MaxQ - MinQ));
    if Q < 0.001 then
      Q := 0.001;
    if Q > MaxQ then
      Q := MaxQ;
    Q := Trunc(Q * 1000.0 + 0.000000001) / 1000.0;
    if Q < 0.001 then
      Exit;
    if Arredondar2(P.PrecoEfetivo * Q) <= ALimiteValor + 0.0001 then
      Result := Q;
  end
  else
  begin
    if P.Unidade = 'DZ' then
      MaxLim := 3
    else if P.Unidade = 'FD' then
      MaxLim := 2
    else
      MaxLim := 5;

    Disp := Trunc(P.EstoqueRemanescente + 0.000000001);
    PorValor := Trunc(ALimiteValor / P.PrecoEfetivo + 0.000000001);
    Lim := MaxLim;
    if Disp < Lim then
      Lim := Disp;
    if PorValor < Lim then
      Lim := PorValor;
    if Lim >= 1 then
      Result := RandomRange(1, Lim + 1);
  end;
end;

function TSimulador.GerarCompra(AValorAlvo, AValorMaximo: Double): TObjectList<TItemCupom>;
var
  Itens: TObjectList<TItemCupom>;
  Bloqueados: TStringList;
  Tentativas: Integer;
  P: TProdutoEstoque;
  Q, ValorItem, ValorAtual, ValorMin, ValorMax, Limite: Double;
  Item: TItemCupom;
begin
  Itens := TObjectList<TItemCupom>.Create(True);
  Bloqueados := TStringList.Create;
  try
    ValorMin := AValorAlvo * TOLERANCIA_MINIMA;
    ValorMax := AValorAlvo * TOLERANCIA_MAXIMA;
    if AValorMaximo < ValorMax then
      ValorMax := AValorMaximo;
    ValorAtual := 0;
    Tentativas := 0;

    while (ValorAtual < ValorMin) and (Itens.Count < MAX_ITENS_POR_CUPOM) and
      (Tentativas < MAX_TENTATIVAS_COMPRA) do
    begin
      Inc(Tentativas);
      P := SortearProduto(Bloqueados);
      if P = nil then
        Break;

      Limite := Arredondar2(ValorMax - ValorAtual);
      Q := GerarQuantidade(P, Limite);
      if Q <= 0 then
      begin
        Bloqueados.Add(P.Codigo);
        Continue;
      end;

      ValorItem := Arredondar2(P.PrecoEfetivo * Q);
      if (ValorItem <= 0) or
        (Arredondar2(ValorAtual + ValorItem) > ValorMax + 0.0001) then
      begin
        Bloqueados.Add(P.Codigo);
        Continue;
      end;

      Item := TItemCupom.Create;
      Item.Produto := P;
      Item.Codigo := P.Codigo;
      Item.CodigoInt := P.CodigoInt;
      Item.CodigoMacro := P.CodigoMacro;
      Item.Nome := P.Nome;
      Item.Unidade := P.Unidade;
      Item.Quantidade := Q;
      Item.QuantidadeOriginal := Q;
      Item.PrecoUnitario := P.PrecoEfetivo;
      Item.ValorTotal := ValorItem;
      Itens.Add(Item);
      Bloqueados.Add(P.Codigo);
      ValorAtual := Arredondar2(ValorAtual + ValorItem);
    end;

    Result := Itens;
    Itens := nil;
  finally
    Itens.Free;
    Bloqueados.Free;
  end;
end;

function TSimulador.AjustarCompra(AItens: TObjectList<TItemCupom>;
  AValorAlvo: Double): Double;
var
  Total, Fator, Excesso, Falta, Q, Desejado, AddQ, AvailQ, SpareQ, OldQ,
    OldV, Price: Double;
  I, Iter, RedInt, NeedInt, SpareInt, AvailInt, DispInt: Integer;
  Item: TItemCupom;
  P: TProdutoEstoque;
  Mudou, Prog: Boolean;
begin
  if (AItens = nil) or (AItens.Count = 0) then
  begin
    Result := 0;
    Exit;
  end;

  Total := SomaItens(AItens);
  if (Total < AValorAlvo) and (Total > 0) then
  begin
    Fator := AValorAlvo / Total;
    if Fator <= MAX_FATOR_AJUSTE then
    begin
      // 1) Escala proporcionalmente, respeitando o estoque remanescente
      for I := 0 to AItens.Count - 1 do
      begin
        Item := AItens[I];
        P := Item.Produto;
        Price := Item.PrecoUnitario;
        if Price <= 0 then
          Continue;

        Desejado := (Item.ValorTotal * Fator) / Price;
        if Item.Unidade = 'KG' then
        begin
          Q := Arredondar3(Desejado);
          AvailQ := Trunc(P.EstoqueRemanescente * 1000.0 + 0.000000001) / 1000.0;
          if Q > AvailQ then
            Q := AvailQ;
        end
        else
        begin
          Q := Round(Desejado);
          DispInt := Trunc(P.EstoqueRemanescente + 0.000000001);
          if Q > DispInt then
            Q := DispInt;
        end;
        if Q < Item.QuantidadeOriginal then
          Q := Item.QuantidadeOriginal;
        Item.Quantidade := Q;
        Item.ValorTotal := Arredondar2(Q * Price);
      end;

      // 2) Reduz eventual excesso de arredondamento, sem cair abaixo da quantidade original
      for Iter := 1 to 100 do
      begin
        Total := SomaItens(AItens);
        if Total <= AValorAlvo + 0.0001 then
          Break;
        Mudou := False;
        for I := AItens.Count - 1 downto 0 do
        begin
          Total := SomaItens(AItens);
          Excesso := Arredondar2(Total - AValorAlvo);
          if Excesso <= 0.0001 then
            Break;
          Item := AItens[I];
          P := Item.Produto;
          Price := Item.PrecoUnitario;
          if Price <= 0 then
            Continue;

          if Item.Unidade = 'KG' then
          begin
            SpareQ := Arredondar3(Item.Quantidade - Item.QuantidadeOriginal);
            if SpareQ > 0 then
            begin
              Q := Ceil(Excesso / Price * 1000.0 - 0.000000001) / 1000.0;
              if Q > SpareQ then
                Q := SpareQ;
              if Q >= 0.001 then
              begin
                Item.Quantidade := Arredondar3(Item.Quantidade - Q);
                Item.ValorTotal := Arredondar2(Item.Quantidade * Price);
                Mudou := True;
              end;
            end;
          end
          else
          begin
            RedInt := Round(Item.Quantidade - Item.QuantidadeOriginal);
            if RedInt > 0 then
            begin
              NeedInt := Ceil(Excesso / Price - 0.000000001);
              if NeedInt > RedInt then
                NeedInt := RedInt;
              if NeedInt >= 1 then
              begin
                Item.Quantidade := Round(Item.Quantidade) - NeedInt;
                if Item.Quantidade < Item.QuantidadeOriginal then
                  Item.Quantidade := Item.QuantidadeOriginal;
                Item.ValorTotal := Arredondar2(Item.Quantidade * Price);
                Mudou := True;
              end;
            end;
          end;
        end;
        if not Mudou then
          Break;
      end;

      // 3) Complementa o valor com incrementos que caibam no alvo e no estoque
      for Iter := 1 to 200 do
      begin
        Total := SomaItens(AItens);
        Falta := Arredondar2(AValorAlvo - Total);
        if Falta < 0.005 then
          Break;
        Prog := False;
        for I := 0 to AItens.Count - 1 do
        begin
          Total := SomaItens(AItens);
          Falta := Arredondar2(AValorAlvo - Total);
          if Falta < 0.005 then
            Break;
          Item := AItens[I];
          P := Item.Produto;
          Price := Item.PrecoUnitario;
          if Price <= 0 then
            Continue;

          if Item.Unidade = 'KG' then
          begin
            AvailQ := Trunc(P.EstoqueRemanescente * 1000.0 + 0.000000001) / 1000.0;
            SpareQ := Arredondar3(AvailQ - Item.Quantidade);
            if SpareQ >= 0.001 then
            begin
              AddQ := Trunc(Falta / Price * 1000.0 + 0.000000001) / 1000.0;
              if AddQ > SpareQ then
                AddQ := SpareQ;
              if AddQ >= 0.001 then
              begin
                OldQ := Item.Quantidade;
                OldV := Item.ValorTotal;
                Item.Quantidade := Arredondar3(Item.Quantidade + AddQ);
                Item.ValorTotal := Arredondar2(Item.Quantidade * Price);
                if SomaItens(AItens) > AValorAlvo + 0.0001 then
                begin
                  Item.Quantidade := OldQ;
                  Item.ValorTotal := OldV;
                end
                else
                begin
                  Prog := True;
                  Break;
                end;
              end;
            end;
          end
          else
          begin
            AvailInt := Trunc(P.EstoqueRemanescente + 0.000000001);
            SpareInt := AvailInt - Round(Item.Quantidade);
            if (SpareInt >= 1) and (Price <= Falta + 0.000000001) then
            begin
              OldQ := Item.Quantidade;
              OldV := Item.ValorTotal;
              Item.Quantidade := Round(Item.Quantidade) + 1;
              Item.ValorTotal := Arredondar2(Item.Quantidade * Price);
              if SomaItens(AItens) > AValorAlvo + 0.0001 then
              begin
                Item.Quantidade := OldQ;
                Item.ValorTotal := OldV;
              end
              else
              begin
                Prog := True;
                Break;
              end;
            end;
          end;
        end;
        if not Prog then
          Break;
      end;
    end;
  end;

  Result := SomaItens(AItens);
end;

procedure TSimulador.IncorporarCompra(ADestino: TObjectList<TCupom>;
  const AForma: string; ACompra: TObjectList<TItemCupom>; ATotal: Double);
var
  Cupom: TCupom;
  I: Integer;
  Item: TItemCupom;
  P: TProdutoEstoque;
begin
  Cupom := TCupom.Create;
  try
    Cupom.FormaPagamento := AForma;
    Cupom.Total := ATotal;
    Cupom.DataHora := FormatDateTime('dd/mm/yyyy hh:nn:ss', Now);
    ACompra.OwnsObjects := False;
    for I := 0 to ACompra.Count - 1 do
    begin
      Item := ACompra[I];
      P := Item.Produto;
      P.EstoqueRemanescente := Arredondar3(P.EstoqueRemanescente - Item.Quantidade);
      if P.EstoqueRemanescente < 0 then
        P.EstoqueRemanescente := 0;
      P.Consumido := Arredondar3(P.Consumido + Item.Quantidade);
      Cupom.Itens.Add(Item);
    end;
    ADestino.Add(Cupom);
  except
    Cupom.Free;
    raise;
  end;
end;

function TSimulador.Gerar(ACredito, ADebito, APix: Double; AQuantidade: Integer;
  ACupons: TObjectList<TCupom>; out AResumo: TResumoSimulacao;
  out AErro: string): Boolean;
var
  I, K, J, Idx, CuponsRestantes, Qtd, QtdMin, QtdAumento, TentativasResid: Integer;
  Nomes: array[0..2] of string;
  Saldos: array[0..2] of Double;
  Formas: array of TFormaInfo;
  TotalSaldos, Media, Fator, Alvo, Rest, Total: Double;
  Compra: TObjectList<TItemCupom>;
  P: TProdutoEstoque;
  C: TCupom;
  TemProduto: Boolean;
begin
  Result := False;
  AErro := '';
  AResumo.Limpar;
  if ACupons = nil then
  begin
    AErro := 'Lista de cupons inválida.';
    Exit;
  end;
  ACupons.Clear;

  for I := 0 to FProdutos.Count - 1 do
    FProdutos[I].ResetarSimulacao;

  TotalSaldos := ACredito + ADebito + APix;
  if TotalSaldos <= 0 then
  begin
    AErro := 'Saldo total insuficiente para gerar cupons!';
    Exit;
  end;
  if AQuantidade <= 0 then
  begin
    AErro := 'A quantidade de cupons deve ser maior que zero.';
    Exit;
  end;

  TemProduto := False;
  for I := 0 to FProdutos.Count - 1 do
  begin
    P := FProdutos[I];
    if P.Incluido and P.PodeIncluir then
    begin
      TemProduto := True;
      Break;
    end;
  end;
  if not TemProduto then
  begin
    AErro := 'Nenhum produto incluído possui estoque positivo e preço válido.';
    Exit;
  end;

  PrepararPesos;

  Nomes[0] := FORMA_CREDITO;
  Nomes[1] := FORMA_DEBITO;
  Nomes[2] := FORMA_PIX;
  Saldos[0] := ACredito;
  Saldos[1] := ADebito;
  Saldos[2] := APix;

  SetLength(Formas, 0);
  for K := 0 to 2 do
  begin
    if Saldos[K] <= 0 then
      Continue;
    Qtd := Trunc((Saldos[K] / TotalSaldos) * AQuantidade);
    if Qtd < 1 then
      Qtd := 1;
    Media := Saldos[K] / Qtd;
    if Media > MEDIA_MAXIMA_POR_CUPOM then
    begin
      QtdMin := Ceil(Saldos[K] / MAX_POR_CUPOM);
      QtdAumento := Trunc(Qtd * 2.0);
      if QtdMin > QtdAumento then
        QtdMin := QtdAumento;
      if QtdMin > Qtd then
        Qtd := QtdMin;
    end;
    SetLength(Formas, Length(Formas) + 1);
    Formas[High(Formas)].Nome := Nomes[K];
    Formas[High(Formas)].SaldoInicial := Saldos[K];
    Formas[High(Formas)].QtdCupons := Qtd;
    Formas[High(Formas)].SaldoRestante := Saldos[K];
  end;

  for K := 0 to High(Formas) do
  begin
    Rest := Formas[K].SaldoInicial;
    Idx := 0;

    while (Rest > 0.01) and (Idx < Formas[K].QtdCupons) do
    begin
      Inc(Idx);
      CuponsRestantes := Formas[K].QtdCupons - Idx + 1;
      if Idx = Formas[K].QtdCupons then
        Alvo := Rest
      else
      begin
        Media := Rest / CuponsRestantes;
        Fator := 0.3 + Random * 1.5; // 0,3 a 1,8
        Alvo := Media * Fator;
        if Alvo > Rest * 0.7 then
          Alvo := Rest * 0.7;
        if Alvo < VALOR_MINIMO_CUPOM then
          Alvo := VALOR_MINIMO_CUPOM;
        if Alvo > Rest then
          Alvo := Rest;
      end;
      Alvo := Arredondar2(Alvo);
      if Alvo < 0.01 then
        Break;

      Compra := GerarCompra(Alvo, Rest);
      if Compra.Count = 0 then
      begin
        Compra.Free;
        Break;
      end;
      Total := AjustarCompra(Compra, Alvo);
      if Total <= 0 then
      begin
        Compra.Free;
        Break;
      end;
      IncorporarCompra(ACupons, Formas[K].Nome, Compra, Total);
      Compra.Free;
      Rest := Arredondar2(Rest - Total);
    end;

    // Sobras acima de R$ 20,00 geram cupons extras
    TentativasResid := 0;
    while (Rest > VALOR_MINIMO_CUPOM) and (TentativasResid < 2000) do
    begin
      Inc(TentativasResid);
      Alvo := Arredondar2(Rest);
      Compra := GerarCompra(Alvo, Rest);
      if Compra.Count = 0 then
      begin
        Compra.Free;
        Break;
      end;
      Total := AjustarCompra(Compra, Alvo);
      if Total <= 0 then
      begin
        Compra.Free;
        Break;
      end;
      IncorporarCompra(ACupons, Formas[K].Nome, Compra, Total);
      Compra.Free;
      Rest := Arredondar2(Rest - Total);
    end;

    if Rest < 0 then
      Rest := 0;
    Formas[K].SaldoRestante := Rest;
  end;

  if ACupons.Count = 0 then
  begin
    AErro := 'Não foi possível gerar cupons com o estoque e os saldos informados.';
    Exit;
  end;

  // Embaralha os cupons e renumera sequencialmente
  for I := ACupons.Count - 1 downto 1 do
  begin
    J := Random(I + 1);
    if J <> I then
      ACupons.Exchange(I, J);
  end;
  for I := 0 to ACupons.Count - 1 do
    ACupons[I].NumeroCupom := I + 1;

  // Resumo da geração
  AResumo.Limpar;
  AResumo.TotalCupons := ACupons.Count;
  for I := 0 to ACupons.Count - 1 do
  begin
    C := ACupons[I];
    AResumo.TotalItens := AResumo.TotalItens + C.Itens.Count;
    AResumo.TotalVendido := AResumo.TotalVendido + C.Total;
    if C.FormaPagamento = FORMA_CREDITO then
      AResumo.VendasCredito := AResumo.VendasCredito + C.Total
    else if C.FormaPagamento = FORMA_DEBITO then
      AResumo.VendasDebito := AResumo.VendasDebito + C.Total
    else if C.FormaPagamento = FORMA_PIX then
      AResumo.VendasPix := AResumo.VendasPix + C.Total;
  end;
  AResumo.TotalVendido := Arredondar2(AResumo.TotalVendido);
  AResumo.VendasCredito := Arredondar2(AResumo.VendasCredito);
  AResumo.VendasDebito := Arredondar2(AResumo.VendasDebito);
  AResumo.VendasPix := Arredondar2(AResumo.VendasPix);

  for K := 0 to High(Formas) do
  begin
    if Formas[K].Nome = FORMA_CREDITO then
      AResumo.SaldoRestanteCredito := Formas[K].SaldoRestante
    else if Formas[K].Nome = FORMA_DEBITO then
      AResumo.SaldoRestanteDebito := Formas[K].SaldoRestante
    else if Formas[K].Nome = FORMA_PIX then
      AResumo.SaldoRestantePix := Formas[K].SaldoRestante;
  end;

  for I := 0 to FProdutos.Count - 1 do
  begin
    P := FProdutos[I];
    if P.Incluido and P.PodeIncluir then
    begin
      AResumo.EstoqueInicialElegivelVenda := AResumo.EstoqueInicialElegivelVenda +
        P.EstoqueInicial * P.PrecoEfetivo;
      AResumo.EstoqueInicialElegivelCusto := AResumo.EstoqueInicialElegivelCusto +
        P.EstoqueInicial * P.PrecoCusto;
      AResumo.EstoqueRestanteElegivelVenda := AResumo.EstoqueRestanteElegivelVenda +
        P.EstoqueRemanescente * P.PrecoEfetivo;
      AResumo.EstoqueRestanteElegivelCusto := AResumo.EstoqueRestanteElegivelCusto +
        P.EstoqueRemanescente * P.PrecoCusto;
      AResumo.ConsumidoCusto := AResumo.ConsumidoCusto + P.Consumido * P.PrecoCusto;
      if P.Consumido > 0.0001 then
        AResumo.ProdutosAfetados := AResumo.ProdutosAfetados + 1;
    end;
    if P.EstoqueInicial > 0.0001 then
    begin
      AResumo.EstoquePositivoTotalVenda := AResumo.EstoquePositivoTotalVenda +
        P.EstoqueInicial * P.PrecoEfetivo;
      AResumo.EstoquePositivoTotalCusto := AResumo.EstoquePositivoTotalCusto +
        P.EstoqueInicial * P.PrecoCusto;
    end;
  end;

  AResumo.EstoqueInicialElegivelVenda := Arredondar2(AResumo.EstoqueInicialElegivelVenda);
  AResumo.EstoqueInicialElegivelCusto := Arredondar2(AResumo.EstoqueInicialElegivelCusto);
  AResumo.EstoqueRestanteElegivelVenda := Arredondar2(AResumo.EstoqueRestanteElegivelVenda);
  AResumo.EstoqueRestanteElegivelCusto := Arredondar2(AResumo.EstoqueRestanteElegivelCusto);
  AResumo.ConsumidoCusto := Arredondar2(AResumo.ConsumidoCusto);
  AResumo.EstoquePositivoTotalVenda := Arredondar2(AResumo.EstoquePositivoTotalVenda);
  AResumo.EstoquePositivoTotalCusto := Arredondar2(AResumo.EstoquePositivoTotalCusto);
  AResumo.ConsumidoVenda := AResumo.TotalVendido;
  if AResumo.EstoqueInicialElegivelVenda > 0 then
    AResumo.ReducaoPercentual := (AResumo.TotalVendido /
      AResumo.EstoqueInicialElegivelVenda) * 100
  else
    AResumo.ReducaoPercentual := 0;

  Result := True;
end;

function FormatarCupomTexto(const ACupom: TCupom): string;
var
  SB: TStringBuilder;
  I: Integer;
  Item: TItemCupom;
  QtdStr, Linha: string;
begin
  SB := TStringBuilder.Create;
  try
    SB.AppendLine(StringOfChar('=', 70));
    SB.AppendLine('              HORTIFRUTI SANTO ANDRÉ');
    SB.AppendLine('              CUPOM FISCAL SIMULADO');
    SB.AppendLine(StringOfChar('=', 70));
    SB.AppendLine('Data/Hora: ' + ACupom.DataHora);
    SB.AppendLine('Cupom Nº: ' + Format('%.4d', [ACupom.NumeroCupom]));
    SB.AppendLine(StringOfChar('-', 70));
    SB.AppendLine('PRODUTOS:');
    SB.AppendLine(StringOfChar('-', 70));

    for I := 0 to ACupom.Itens.Count - 1 do
    begin
      Item := ACupom.Itens[I];
      if Item.Unidade = 'KG' then
        QtdStr := FormatQuantidade(Item.Quantidade, Item.Unidade) + ' KG'
      else
        QtdStr := FormatQuantidade(Item.Quantidade, Item.Unidade) + ' ' + Item.Unidade;
      Linha := 'COD: ' + Item.CodigoMacro +
        ' | QTD: ' + PadDireita(QtdStr, 12) +
        ' | ' + PadDireita(Item.Nome, 25) +
        ' | R$ ' + PadEsquerda(FormatValor(Item.PrecoUnitario), 7) +
        ' | Total: R$ ' + PadEsquerda(FormatValor(Item.ValorTotal), 8);
      SB.AppendLine(Linha);
    end;

    SB.AppendLine(StringOfChar('-', 70));
    SB.AppendLine('TOTAL DA COMPRA: ' + FormatMoeda(ACupom.Total));
    SB.AppendLine('FORMA DE PAGAMENTO: ' + ACupom.FormaPagamento);
    SB.AppendLine(StringOfChar('=', 70));
    SB.AppendLine('');
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

function MontarTextoCompleto(ACupons: TObjectList<TCupom>;
  const AResumo: TResumoSimulacao): string;
var
  SB: TStringBuilder;
  I: Integer;
begin
  SB := TStringBuilder.Create;
  try
    for I := 0 to ACupons.Count - 1 do
      SB.Append(FormatarCupomTexto(ACupons[I]));

    SB.AppendLine(StringOfChar('=', 70));
    SB.AppendLine('                    RESUMO DA GERAÇÃO');
    SB.AppendLine(StringOfChar('=', 70));
    SB.AppendLine('Total de cupons gerados: ' + IntToStr(AResumo.TotalCupons));
    SB.AppendLine('Total de itens: ' + IntToStr(AResumo.TotalItens));
    SB.AppendLine('Produtos com baixa de estoque: ' + IntToStr(AResumo.ProdutosAfetados));
    SB.AppendLine('Total vendido na simulação: ' + FormatMoeda(AResumo.TotalVendido));
    SB.AppendLine('Estoque elegível inicial (venda): ' +
      FormatMoeda(AResumo.EstoqueInicialElegivelVenda));
    SB.AppendLine('Estoque restante elegível (venda): ' +
      FormatMoeda(AResumo.EstoqueRestanteElegivelVenda));
    SB.AppendLine('Estoque consumido (custo): ' + FormatMoeda(AResumo.ConsumidoCusto));
    SB.AppendLine('Redução do estoque elegível: ' +
      FormatPercentual(AResumo.ReducaoPercentual));
    SB.AppendLine('Vendas Cartão de Crédito: ' + FormatMoeda(AResumo.VendasCredito));
    SB.AppendLine('Vendas Cartão de Débito: ' + FormatMoeda(AResumo.VendasDebito));
    SB.AppendLine('Vendas Pix: ' + FormatMoeda(AResumo.VendasPix));
    SB.AppendLine('Saldo restante Cartão de Crédito: ' +
      FormatMoeda(AResumo.SaldoRestanteCredito));
    SB.AppendLine('Saldo restante Cartão de Débito: ' +
      FormatMoeda(AResumo.SaldoRestanteDebito));
    SB.AppendLine('Saldo restante Pix: ' + FormatMoeda(AResumo.SaldoRestantePix));
    SB.AppendLine(StringOfChar('=', 70));
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

function EscapeJSON(const S: string): string;
var
  I: Integer;
  C: Char;
  SB: TStringBuilder;
begin
  SB := TStringBuilder.Create;
  try
    for I := 1 to Length(S) do
    begin
      C := S[I];
      case C of
        '"': SB.Append('\"');
        '\': SB.Append('\\');
        #8: SB.Append('\b');
        #9: SB.Append('\t');
        #10: SB.Append('\n');
        #13: SB.Append('\r');
      else
        if Ord(C) < 32 then
          SB.Append('\u' + IntToHex(Ord(C), 4))
        else
          SB.Append(C);
      end;
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

function ExportarCuponsJSON(ACupons: TObjectList<TCupom>): string;
var
  SB: TStringBuilder;
  I, J: Integer;
  C: TCupom;
  Item: TItemCupom;
begin
  SB := TStringBuilder.Create;
  try
    SB.AppendLine('[');
    for I := 0 to ACupons.Count - 1 do
    begin
      C := ACupons[I];
      SB.AppendLine('  {');
      SB.AppendLine('    "numero_cupom": ' + IntToStr(C.NumeroCupom) + ',');
      SB.AppendLine('    "forma_pagamento": "' + EscapeJSON(C.FormaPagamento) + '",');
      SB.AppendLine('    "total": ' + FormatoJSONMoeda(C.Total) + ',');
      SB.AppendLine('    "data_hora": "' + EscapeJSON(C.DataHora) + '",');
      SB.AppendLine('    "produtos": [');
      for J := 0 to C.Itens.Count - 1 do
      begin
        Item := C.Itens[J];
        SB.AppendLine('      {');
        if Item.CodigoInt > 0 then
          SB.AppendLine('        "codigo": ' + IntToStr(Item.CodigoInt) + ',')
        else
          SB.AppendLine('        "codigo": "' + EscapeJSON(Item.Codigo) + '",');
        SB.AppendLine('        "nome": "' + EscapeJSON(Item.Nome) + '",');
        SB.AppendLine('        "unidade": "' + EscapeJSON(Item.Unidade) + '",');
        SB.AppendLine('        "quantidade": ' + FormatoJSONNumero(Item.Quantidade) + ',');
        SB.AppendLine('        "preco_unitario": ' + FormatoJSONMoeda(Item.PrecoUnitario) + ',');
        SB.AppendLine('        "valor_total": ' + FormatoJSONMoeda(Item.ValorTotal));
        SB.Append('      }');
        if J < C.Itens.Count - 1 then
          SB.AppendLine(',')
        else
          SB.AppendLine('');
      end;
      SB.AppendLine('    ]');
      SB.Append('  }');
      if I < ACupons.Count - 1 then
        SB.AppendLine(',')
      else
        SB.AppendLine('');
    end;
    SB.AppendLine(']');
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure SalvarTextoUTF8(const ACaminho, ATexto: string);
var
  Bytes: TBytes;
  FS: TFileStream;
begin
  Bytes := TEncoding.UTF8.GetBytes(ATexto);
  FS := TFileStream.Create(ACaminho, fmCreate);
  try
    if Length(Bytes) > 0 then
      FS.WriteBuffer(Bytes[0], Length(Bytes));
  finally
    FS.Free;
  end;
end;

end.
