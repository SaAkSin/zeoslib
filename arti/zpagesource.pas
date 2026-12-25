{ The rows of a TPagedQuery of Arti Studio from a connection of ZeosLib, for lists that are too
  long for the memory. A program that uses this unit needs the VCL of Arti Studio, and the
  other units of the package do not need this one.

  This file is part of the package of ZeosLib for Arti Studio, and has the same license as
  ZeosLib. See COPYING.LGPL.txt and COPYING.ZEOS.txt. }
unit ZPageSource;

interface

uses
  SysUtils, Classes, DB, ZConnection, ZDataset, Data.Paging, Data.Paging.Sql;

type
  { The pages are read in other threads, and each of them has a connection of its own with the
    settings of this one. So the events of the connection do not come for them, and a database
    of SQLite needs a file. }
  TZPageSource = class(TCustomSqlPageSource)
  private
    FConnection: TZConnection;
    procedure SetConnection(Value: TZConnection);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    function CreateReader: TPageReader; override;
  published
    { It does not have to be connected. }
    property Connection: TZConnection read FConnection write SetConnection;
  end;

implementation

type
  TZPageReader = class(TSqlPageReader)
  private
    FConnection: TZConnection;
    FQuery: TZReadOnlyQuery;
    { The last statement has failed, maybe because the connection is lost. }
    FFailed: Boolean;
  protected
    procedure BeginWork; override;
    procedure EndWork(Commit: Boolean); override;
    function Open(const Sql: string): TDataSet; override;
    function Execute(const Sql: string): Int64; override;
  public
    destructor Destroy; override;
  end;

{ TZPageSource }

procedure TZPageSource.SetConnection(Value: TZConnection);
begin
  if Value = FConnection then Exit;
  if FConnection <> nil then
    FConnection.RemoveFreeNotification(Self);
  FConnection := Value;
  if Value <> nil then
    Value.FreeNotification(Self);
  Changed;
end;

procedure TZPageSource.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FConnection) then
  begin
    FConnection := nil;
    Changed;
  end;
end;

function TZPageSource.CreateReader: TPageReader;
var
  Reader: TZPageReader;
begin
  if FConnection = nil then
    raise EPaging.CreateFmt('%s needs a Connection.', [Name]);
  NeedText;
  Reader := TZPageReader.Create(Trim(SQL.Text), TableName, DialectOf(FConnection.Protocol));
  Reader.FConnection := TZConnection.Create(nil);
  CopySettings(FConnection, Reader.FConnection, ['Connected', 'AutoCommit', 'SQLHourGlass']);
  Reader.FConnection.LoginPrompt := False;
  Reader.FQuery := TZReadOnlyQuery.Create(Reader.FConnection);
  Reader.FQuery.Connection := Reader.FConnection;
  Reader.FQuery.ParamCheck := False;
  Reader.FQuery.IsUniDirectional := True;
  Result := Reader;
end;

{ TZPageReader }

destructor TZPageReader.Destroy;
begin
  FConnection.Free;
  inherited Destroy;
end;

procedure TZPageReader.BeginWork;
begin
  if not FConnection.Connected then
  begin
    FConnection.Connect;
    if FDialect = sdSqlite then
      { Another thread may be writing. }
      FConnection.ExecuteDirect('pragma busy_timeout = 10000');
  end;
  if FConnection.AutoCommit then
    FConnection.StartTransaction;
end;

procedure TZPageReader.EndWork(Commit: Boolean);
begin
  if FFailed then
  begin
    { The next work begins with a new connection. This one may not even close any more. }
    FFailed := False;
    try
      FQuery.Close;
      FConnection.Rollback;
    except
      on E: Exception do ;
    end;
    try
      FConnection.Disconnect;
    except
      on E: Exception do ;
    end;
    Exit;
  end;
  FQuery.Close;
  if FConnection.AutoCommit then Exit;
  if Commit then
    FConnection.Commit
  else
    FConnection.Rollback;
end;

function TZPageReader.Open(const Sql: string): TDataSet;
begin
  FQuery.Close;
  FFailed := True;
  FQuery.SQL.Text := Sql;
  FQuery.Open;
  FFailed := False;
  Result := FQuery;
end;

function TZPageReader.Execute(const Sql: string): Int64;
var
  Rows: Integer;
begin
  FQuery.Close;
  FFailed := True;
  FConnection.ExecuteDirect(Sql, Rows);
  FFailed := False;
  Result := Rows;
end;

initialization

finalization
  EndPageWorkers;

end.
