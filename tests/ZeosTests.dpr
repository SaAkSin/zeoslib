{ Writes and reads each database that is given, and always SQLite in a file.

  ZEOS_TESTS holds the other databases, one a line: protocol;host;port;database;user;password;library.
  The library may be empty. The tests replace the table arti_zeos_test there. }
program ZeosTests;

{$APPTYPE CONSOLE}

uses
  {$ifdef UNIX}cwstring,{$endif}
  SysUtils, Classes, DB, FmtBCD, ZConnection, ZDataset, ZSqlUpdate, ZSqlProcessor, ZMemTable,
  ZStoredProcedure, ZSqlMetadata, ZSqlMonitor, ZConnectionGroup, ZGroupedConnection,
  ZTransaction, ZSequence, ZExceptions;

const
  Hangul = '한글 😀 äö';

var
  Failed: Integer;
  Invariant: TFormatSettings;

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
  Query: TZQuery;
  Other: TZReadOnlyQuery;
  Table: TZTable;
  Script: TZSQLProcessor;
  Meta: TZSQLMetadata;
  Kind, BlobType, Amount, Text: string;
  Bytes: TBytes;
  I: Integer;
  Found: Boolean;
  Moment: TDateTime;

  procedure Open(const SQL: string);
  begin
    Other.Close;
    Other.SQL.Text := SQL;
    Other.Open;
  end;

begin
  Kind := Protocol + ': ';
  Connection := TZConnection.Create(nil);
  Query := TZQuery.Create(Connection);
  Other := TZReadOnlyQuery.Create(Connection);
  Table := TZTable.Create(Connection);
  Script := TZSQLProcessor.Create(Connection);
  Meta := TZSQLMetadata.Create(Connection);
  try
    Connection.Protocol := Protocol;
    Connection.HostName := Host;
    Connection.Port := StrToIntDef(Port, 0);
    Connection.Database := Database;
    Connection.User := User;
    Connection.Password := Password;
    Connection.LibraryLocation := Lib;
    if Protocol = 'postgresql' then
      Connection.ClientCodepage := 'UTF8'
    else if Protocol = 'firebird' then
      Connection.ClientCodepage := 'UTF8'
    else if Protocol <> 'sqlite' then
      Connection.ClientCodepage := 'utf8mb4';
    Connection.Connect;
    WriteLn('     ', Kind, Connection.ServerVersionStr);
    Query.Connection := Connection;
    Other.Connection := Connection;
    Table.Connection := Connection;
    Script.Connection := Connection;
    Meta.Connection := Connection;

    Meta.MetadataType := mdTables;
    Meta.Open;
    Found := False;
    while not Meta.EOF do
    begin
      if SameText(Meta.FieldByName('TABLE_NAME').AsString, 'arti_zeos_test') then
        Found := True;
      Meta.Next;
    end;
    Meta.Close;
    if Found then
      Connection.ExecuteDirect('drop table arti_zeos_test');
    BlobType := 'blob';
    if Protocol = 'postgresql' then
      BlobType := 'bytea';
    Script.Script.Text := 'create table arti_zeos_test (id integer not null primary key, ' +
      'name varchar(60), amount decimal(15,4), moment timestamp, small smallint, ratio real, ' +
      'exact double precision, data ' + BlobType + ');' +
      LineEnding + 'insert into arti_zeos_test (id, name) values (1, ''처음; 둘째'');';
    Script.Execute;
    Open('select * from arti_zeos_test');
    Check(Kind + 'script', (Other.RecordCount = 1) and
      (Other.FieldByName('name').AsString = '처음; 둘째'));

    Moment := EncodeDate(2026, 12, 24) + EncodeTime(21, 38, 48, 0);
    SetLength(Bytes, 256);
    for I := 0 to 255 do
      Bytes[I] := I;
    { SQLite keeps decimals as floating point }
    Amount := '12345678901.2345';
    if Protocol = 'sqlite' then
      Amount := '1234.5';
    Query.SQL.Text := 'insert into arti_zeos_test (id, name, amount, moment, small, ratio, ' +
      'exact, data) values (:id, :name, :amount, :moment, :small, :ratio, :exact, :data)';
    Query.ParamByName('id').AsInteger := 2;
    Query.ParamByName('name').AsString := Hangul;
    Query.ParamByName('amount').AsFMTBCD := StrToBCD(Amount, Invariant);
    Query.ParamByName('moment').AsDateTime := Moment;
    Query.ParamByName('small').AsSmallInt := -5;
    Query.ParamByName('ratio').AsFloat := 0.75;
    Query.ParamByName('exact').AsFloat := 1 / 3;
    Query.ParamByName('data').AsBlob := Bytes;
    Query.ExecSQL;
    Check(Kind + 'rows affected', Query.RowsAffected = 1);
    Open('select * from arti_zeos_test where id = 2');
    Text := Other.FieldByName('name').AsString;
    Check(Kind + 'text: ' + Text, Text = Hangul);
    Text := BCDToStr(Other.FieldByName('amount').AsBCD, Invariant);
    Check(Kind + 'decimal: ' + Text, Text = Amount);
    Check(Kind + 'date and time',
      Abs(Other.FieldByName('moment').AsDateTime - Moment) < 1 / SecsPerDay / 2);
    Check(Kind + 'numbers', (Other.FieldByName('small').AsInteger = -5) and
      (Other.FieldByName('ratio').AsFloat = 0.75) and
      { MariaDB and MySQL get 15 digits, as long as the statement is not prepared there }
      (Abs(Other.FieldByName('exact').AsFloat - 1 / 3) < 1E-14));
    Bytes := Other.FieldByName('data').AsBytes;
    Check(Kind + 'blob', (Length(Bytes) = 256) and (Bytes[0] = 0) and (Bytes[255] = 255));
    Open('select * from arti_zeos_test where name = ''' + Hangul + '''');
    Check(Kind + 'text in SQL', Other.RecordCount = 1);

    Query.SQL.Text := 'select id, name from arti_zeos_test order by id';
    Query.Open;
    Query.Append;
    Query.Fields[0].AsInteger := 3;
    Query.Fields[1].AsString := '셋째';
    Query.Post;
    Query.First;
    Query.Edit;
    Query.Fields[1].AsString := '바뀜';
    Query.Post;
    Check(Kind + 'Locate', Query.Locate('name', Hangul, []) and
      (Query.FieldByName('id').AsInteger = 2));
    Query.Delete;
    Query.Close;
    Open('select name from arti_zeos_test order by id');
    Text := '';
    while not Other.EOF do
    begin
      Text := Text + Other.Fields[0].AsString + ' ';
      Other.Next;
    end;
    Check(Kind + 'dataset: ' + Text, Text = '바뀜 셋째 ');

    Connection.StartTransaction;
    Connection.ExecuteDirect('delete from arti_zeos_test');
    Connection.Rollback;
    Open('select count(*) from arti_zeos_test');
    Check(Kind + 'rollback', Other.Fields[0].AsInteger = 2);

    if Protocol = 'firebird' then
      Table.TableName := 'ARTI_ZEOS_TEST'
    else
      Table.TableName := 'arti_zeos_test';
    Table.Open;
    Check(Kind + 'table', (Table.RecordCount = 2) and (Table.FieldCount = 8));
    Table.Close;

    Found := False;
    try
      Connection.ExecuteDirect('select nothing from 없는_표');
    except
      on E: EZSQLException do
        Found := E.Message <> '';
    end;
    Check(Kind + 'error', Found);
    { Firebird does not drop a table that was read in this connection }
    Connection.Disconnect;
    Connection.Connect;
    Connection.ExecuteDirect('drop table arti_zeos_test');
  except
    on E: Exception do
      Check(Kind + E.ClassName + ': ' + E.Message, False);
  end;
  Connection.Free;
end;

procedure TestMemTable;
var
  Table: TZMemTable;
begin
  Table := TZMemTable.Create(nil);
  try
    Table.FieldDefs.Add('id', ftInteger);
    Table.FieldDefs.Add('name', ftString, 40);
    Table.Open;
    Table.AppendRecord([1, '나무']);
    Table.AppendRecord([2, '가지']);
    Check('memory table', (Table.RecordCount = 2) and Table.Locate('id', 1, []) and
      (Table.FieldByName('name').AsString = '나무'));
  finally
    Table.Free;
  end;
end;

{ The original wrote bytes that a form in text loses. }
procedure TestGroup;
var
  Group: TZConnectionGroup;
  Binary, Text, Again: TMemoryStream;
begin
  Group := TZConnectionGroup.Create(nil);
  Binary := TMemoryStream.Create;
  Text := TMemoryStream.Create;
  Again := TMemoryStream.Create;
  try
    Group.Password := 'secret 한글';
    Binary.WriteComponent(Group);
    Binary.Position := 0;
    ObjectBinaryToText(Binary, Text);
    Text.Position := 0;
    ObjectTextToBinary(Text, Again);
    Again.Position := 0;
    Group.Password := '';
    Again.ReadComponent(Group);
    Check('password of a group: ' + Group.Password, Group.Password = 'secret 한글');
  finally
    Again.Free;
    Text.Free;
    Binary.Free;
    Group.Free;
  end;
end;

var
  Databases: TStringList;
  Parts: TStringArray;
  FileName: string;
  I: Integer;
begin
  SetMultiByteConversionCodePage(CP_UTF8);
  Invariant := DefaultFormatSettings;
  Invariant.DecimalSeparator := '.';
  Invariant.ThousandSeparator := #0;
  Databases := TStringList.Create;
  FileName := IncludeTrailingPathDelimiter(GetTempDir) + 'arti-zeos-한글.db';
  DeleteFile(FileName);
  TestDatabase('sqlite', '', '', FileName, '', '', '');
  DeleteFile(FileName);
  Databases.Text := GetEnvironmentVariable('ZEOS_TESTS');
  for I := 0 to Databases.Count - 1 do
    if Trim(Databases[I]) <> '' then
    begin
      Parts := (Databases[I] + ';;;;;;').Split([';']);
      TestDatabase(Parts[0], Parts[1], Parts[2], Parts[3], Parts[4], Parts[5], Parts[6]);
    end;
  Databases.Free;
  TestMemTable;
  TestGroup;
  if Failed > 0 then
  begin
    WriteLn(Failed, ' failed');
    Halt(1);
  end;
  WriteLn('All tests passed');
end.
