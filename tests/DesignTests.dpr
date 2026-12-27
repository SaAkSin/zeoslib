{ What the IDE of Arti Studio makes of the package. It is given the .dpk. }
program DesignTests;

{$APPTYPE CONSOLE}

uses
  SysUtils, Classes, TypInfo, DesignIntf, DesignEditors, Ide.Components, Ide.Icons,
  Ide.Packages, ZConnection, ZeosArtiReg;

type
  TReader = class
    Values: string;
    procedure AddValue(const S: string);
    procedure AddProperty(const Prop: IProperty);
  end;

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

procedure TReader.AddValue(const S: string);
begin
  Values := Values + S + ' ';
end;

procedure TReader.AddProperty(const Prop: IProperty);
begin
  if Prop.GetName = 'Protocol' then
    Prop.GetValues(AddValue);
end;

procedure TestPackage(const FileName: string);
var
  List: TPackageList;
  Item: TPackage;
begin
  List := TPackageList.Create;
  try
    Item := List.Add(FileName);
    Check('no error: ' + Item.Error, Item.Error = '');
    Check('nothing missing: ' + Item.Missing.CommaText, Item.Missing.Count = 0);
    Check('unit with Register: ' + Item.RegisterUnits.CommaText,
      SameText(Item.RegisterUnits.CommaText, 'ZeosArtiReg'));
    Check('pictures', Item.Icons.Count = 1);
  finally
    List.Free;
  end;
end;

procedure TestPalette;
var
  I, Count: Integer;
begin
  RegisterUnit('ZeosArtiReg', Register);
  LoadIcons(ExtractFilePath(ParamStr(1)) + '../design/ZComponent.dcr');
  Check('no errors: ' + RegisterErrors, RegisterErrors = '');
  Count := 0;
  for I := 0 to High(PaletteItems) do
    if PaletteItems[I].Page = 'Zeos Access' then
    begin
      Inc(Count);
      Check('picture of ' + PaletteItems[I].ComponentClass.ClassName,
        FindIcon(PaletteItems[I].ComponentClass.ClassName) <> nil);
    end;
  Check('components: ' + IntToStr(Count), Count = 18);
  Check('unit of TZConnection', UnitOfClass(TZConnection) = 'ZConnection');
end;

procedure TestProtocols;
var
  Connection: TZConnection;
  Selection: IDesignerSelections;
  Reader: TReader;
begin
  Connection := TZConnection.Create(nil);
  Reader := TReader.Create;
  try
    Selection := CreateSelectionList;
    Selection.Add(Connection);
    GetComponentProperties(Selection, tkAny, nil, Reader.AddProperty);
    Check('protocols: ' + Reader.Values, (Pos('postgresql ', Reader.Values) > 0) and
      (Pos('sqlite ', Reader.Values) > 0) and (Pos('mariadb ', Reader.Values) > 0));
  finally
    Selection := nil;
    Reader.Free;
    Connection.Free;
  end;
end;

begin
  TestPackage(ParamStr(1));
  TestPalette;
  TestProtocols;
  if Failed > 0 then
  begin
    WriteLn(Failed, ' failed');
    Halt(1);
  end;
  WriteLn('All tests of the package for the IDE passed');
end.
