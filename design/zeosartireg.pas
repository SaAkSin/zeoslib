{ What the IDE of Arti Studio needs for ZeosLib: the page of the palette, the pictures, and
  lists for the Object Inspector. Programs do not use this unit, because DesignIntf only
  exists in the IDE. It takes the place of ZComponentReg, which needs Delphi or Lazarus.

  This file is part of the package of ZeosLib for Arti Studio, and has the same license as
  ZeosLib. See COPYING.LGPL.txt and COPYING.ZEOS.txt. }
unit ZeosArtiReg;

interface

procedure Register;

implementation

{$R ZComponent.dcr}

uses
  SysUtils, Classes, TypInfo, DesignIntf, DesignEditors, ZAbstractConnection, ZAbstractRODataset,
  ZConnection, ZConnectionGroup, ZDataset, ZEventListener, ZGroupedConnection, ZIBEventAlerter,
  ZPageSource, ZPgEventAlerter, ZSequence, ZSqlMetadata, ZSqlMonitor, ZSqlProcessor, ZSqlUpdate,
  ZStoredProcedure;

type
  { A name that can be picked from a list, and also typed }
  TNameProperty = class(TStringProperty)
  protected
    procedure GetNames(List: TStrings); virtual; abstract;
  public
    function GetAttributes: TPropertyAttributes; override;
    procedure GetValues(Proc: TGetStrProc); override;
  end;

  TProtocolProperty = class(TNameProperty)
  protected
    procedure GetNames(List: TStrings); override;
  end;

  { Names in the database. The list is empty while the connection is closed, so that the
    Object Inspector never connects by itself. }
  TDatabaseNameProperty = class(TNameProperty)
  protected
    procedure GetNames(List: TStrings); override;
    procedure ReadNames(Connection: TZAbstractConnection; List: TStrings); virtual; abstract;
  end;

  TTableNameProperty = class(TDatabaseNameProperty)
  protected
    procedure ReadNames(Connection: TZAbstractConnection; List: TStrings); override;
  end;

  TStoredProcNameProperty = class(TDatabaseNameProperty)
  protected
    procedure ReadNames(Connection: TZAbstractConnection; List: TStrings); override;
  end;

{ TNameProperty }

function TNameProperty.GetAttributes: TPropertyAttributes;
begin
  Result := inherited GetAttributes + [paValueList];
end;

procedure TNameProperty.GetValues(Proc: TGetStrProc);
var
  List: TStringList;
  I: Integer;
begin
  List := TStringList.Create;
  try
    GetNames(List);
    List.Sort;
    for I := 0 to List.Count - 1 do
      Proc(List[I]);
  finally
    List.Free;
  end;
end;

{ TProtocolProperty }

procedure TProtocolProperty.GetNames(List: TStrings);
var
  Connection: TZConnection;
begin
  { The names do not depend on the connection. }
  Connection := TZConnection.Create(nil);
  try
    Connection.GetProtocolNames(List);
  finally
    Connection.Free;
  end;
end;

{ TDatabaseNameProperty }

procedure TDatabaseNameProperty.GetNames(List: TStrings);
var
  Connection: TObject;
begin
  Connection := GetObjectProp(GetComponent(0), 'Connection');
  if (Connection is TZAbstractConnection) and TZAbstractConnection(Connection).Connected then
    ReadNames(TZAbstractConnection(Connection), List);
end;

procedure TTableNameProperty.ReadNames(Connection: TZAbstractConnection; List: TStrings);
begin
  Connection.GetTableNames('', List);
end;

procedure TStoredProcNameProperty.ReadNames(Connection: TZAbstractConnection; List: TStrings);
begin
  Connection.GetStoredProcNames('', List);
end;

procedure Register;
begin
  RegisterComponents('Zeos Access', [TZConnection, TZTransaction, TZReadOnlyQuery, TZQuery,
    TZTable, TZMemTable, TZUpdateSQL, TZConnectionGroup, TZGroupedConnection, TZEventListener,
    TZStoredProc, TZSQLMetadata, TZSQLProcessor, TZSQLMonitor, TZSequence, TZIBEventAlerter,
    TZPgEventAlerter, TZPageSource]);
  RegisterClasses([TZDateField, TZDateTimeField, TZTimeField, TZBooleanField, TZSmallIntField,
    TZShortIntField, TZWordField, TZByteField, TZIntegerField, TZInt64Field, TZCardinalField,
    TZUInt64Field, TZDoubleField, TZSingleField, TZBCDField, TZFMTBCDField, TZGuidField,
    TZRawStringField, TZUnicodeStringField, TZBytesField, TZVarBytesField, TZRawCLobField,
    TZUnicodeCLobField, TZBlobField]);
  RegisterPropertyEditor(TypeInfo(string), TZConnection, 'Protocol', TProtocolProperty);
  RegisterPropertyEditor(TypeInfo(string), TZConnectionGroup, 'Protocol', TProtocolProperty);
  RegisterPropertyEditor(TypeInfo(string), TZTable, 'TableName', TTableNameProperty);
  RegisterPropertyEditor(TypeInfo(string), TZPageSource, 'TableName', TTableNameProperty);
  RegisterPropertyEditor(TypeInfo(string), TZStoredProc, 'StoredProcName',
    TStoredProcNameProperty);
end;

end.
