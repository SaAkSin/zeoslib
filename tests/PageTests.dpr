{ Reads and writes with TZPageSource. The databases are those of ZEOS_TESTS, as in ZeosTests, and
  always SQLite in the directory of the first parameter. The tests replace the table
  arti_page_test there. }
program PageTests;

{$APPTYPE CONSOLE}

uses
  {$ifdef UNIX}cwstring,{$endif}
  SysUtils, Classes, Variants, ZDbcIntfs, ZConnection, ZDataset, Data.Paging, Data.Paging.Sql, ZPageSource;

const
  RowCount = 500;

var
  Failed: Integer;

procedure Check(const Name: string; Good: Boolean);
begin
  if Good then
    WriteLn('ok   ', Name)
  else
  begin
    WriteLn('FAIL ', Name);
    Inc(Failed);
  end;
end;

procedure TestDatabase(const Protocol, Host, Port, Database, User, Password, Lib: string);
var
  Connection: TZConnection;
  Source: TZPageSource;
  Query: TPagedQuery;
  Row: TPagedRow;
  Kind: string;
  Text: string;
  I, Wrong, Last, Amount: Integer;

  function Ask(const Sql: string): string;
  var
    Data: TZReadOnlyQuery;
  begin
    Data := TZReadOnlyQuery.Create(nil);
    try
      Data.Connection := Connection;
      Data.SQL.Text := Sql;
      Data.Open;
      Result := Data.Fields[0].AsString;
    finally
      Data.Free;
    end;
  end;

begin
  Kind := Protocol + ' pages: ';
  Connection := TZConnection.Create(nil);
  Source := TZPageSource.Create(nil);
  Query := TPagedQuery.Create(nil);
  Row := nil;
  try
    Connection.Protocol := Protocol;
    Connection.HostName := Host;
    Connection.Port := StrToIntDef(Port, 0);
    Connection.Database := Database;
    Connection.User := User;
    Connection.Password := Password;
    Connection.LibraryLocation := Lib;
    if (Protocol = 'postgresql') or (Protocol = 'firebird') then
      Connection.ClientCodepage := 'UTF8'
    else if Protocol <> 'sqlite' then
      Connection.ClientCodepage := 'utf8mb4';
    { Firebird would not show what other connections have written since the first query. }
    if Protocol = 'firebird' then
      Connection.TransactIsolationLevel := tiReadCommitted;
    Connection.Connect;
    try
      Connection.ExecuteDirect('drop table arti_page_test');
    except
      { The first time }
    end;
    Connection.ExecuteDirect('create table arti_page_test (id integer not null primary key, ' +
      'name varchar(60), amount integer not null, price decimal(12, 2))');
    for I := 1 to RowCount do
      Connection.ExecuteDirect(Format('insert into arti_page_test values (%d, ''이름 %d'', %d, ' +
        '12.50)', [I, I, I * 7919 mod 20]));

    Source.Connection := Connection;
    Source.TableName := 'arti_page_test';
    Query.Source := Source;
    Query.PageSize := 20;
    Query.KeepPages := 3;
    Query.OrderBy := 'amount desc';
    Query.Open;
    Check(Kind + 'open ' + Query.ErrorText, Query.WaitForTotal and (Query.Total = RowCount));
    Wrong := 0;
    Last := MaxInt;
    for I := 0 to RowCount - 1 do
    begin
      if not Query.WaitForRows(I) then
        Inc(Wrong);
      Amount := StrToIntDef(VarToStr(Query[I, 'amount']), MaxInt);
      if Amount > Last then
        Inc(Wrong);
      Last := Amount;
    end;
    Check(Kind + 'the order', (Wrong = 0) and (Last = 0));
    Query.Refresh;
    Check(Kind + 'a jump', Query.WaitForRows(300) and
      (VarToStr(Query[300, 'amount']) = Ask('select amount from arti_page_test where id = ' +
      VarToStr(Query[300, 'id']))) and (Query[300, 'price'] = 12.5));

    Query.Where('name', 'contains', '이름 49');
    Check(Kind + 'a condition', Query.WaitForTotal and (Query.Total = 11));
    Query.ClearWhere;
    Query.Wait;
    Row := Query.NewRow;
    Row['id'] := RowCount + 1;
    Row['name'] := '한글 ''\ 😀';
    Row['amount'] := 100;
    Row['price'] := 1.25;
    Check(Kind + 'a new row', Query.Write(Row) = 0);
    Text := Ask('select name from arti_page_test where id = ' + IntToStr(RowCount + 1));
    Check(Kind + 'its text: ' + Text, Text = '한글 ''\ 😀');
    Row['amount'] := -1;
    Check(Kind + 'another place', Query.Write(Row) = RowCount);
    Query.Delete(Row);
    Check(Kind + 'deleted', Ask('select count(*) from arti_page_test') = IntToStr(RowCount));

    Source.TableName := 'arti_page_nothing';
    Check(Kind + 'a wrong table', not Query.Wait and (Query.ErrorText <> ''));
    Source.TableName := 'arti_page_test';
    Check(Kind + 'and the right one again ' + Query.ErrorText, Query.Wait);
  finally
    Row.Free;
    Query.Free;
    Source.Free;
    Connection.Free;
  end;
end;

procedure TestAll;
var
  List: TStringList;
  Parts: TStringArray;
  I: Integer;
begin
  DeleteFile(IncludeTrailingPathDelimiter(ParamStr(1)) + 'pages.sqlite');
  TestDatabase('sqlite', '', '', IncludeTrailingPathDelimiter(ParamStr(1)) + 'pages.sqlite', '',
    '', '');
  List := TStringList.Create;
  try
    List.Text := GetEnvironmentVariable('ZEOS_TESTS');
    for I := 0 to List.Count - 1 do
    begin
      if Trim(List[I]) = '' then Continue;
      Parts := List[I].Split([';']);
      if Length(Parts) <> 7 then
        raise Exception.Create('A line of ZEOS_TESTS needs seven parts: ' + List[I]);
      TestDatabase(Parts[0], Parts[1], Parts[2], Parts[3], Parts[4], Parts[5], Parts[6]);
    end;
  finally
    List.Free;
  end;
end;

begin
  SetMultiByteConversionCodePage(CP_UTF8);
  try
    TestAll;
  except
    on E: Exception do Check(E.ClassName + ': ' + E.Message, False);
  end;
  if Failed > 0 then
  begin
    WriteLn(Failed, ' failed');
    Halt(1);
  end;
  WriteLn('All tests of the pages passed');
end.
