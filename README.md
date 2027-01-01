# ZeosLib
> 아띠 스튜디오 패키지로 만든 ZeosLib. PostgreSQL, MySQL, SQLite 등의 데이터베이스를 같은 컴포넌트로 씁니다

데이터베이스 회사가 주는 클라이언트 라이브러리만 있으면 됩니다. 화면이 없는 프로그램과 리눅스 서버에서도 쓸 수 있습니다.

소스는 [ZeosLib 8.0.0](https://sourceforge.net/projects/zeoslib/)에서 가져왔고, 바꾼 것은 [원본과 다른 점](#원본과-다른-점)에 있습니다. 원본 프로젝트가 만든 공식 패키지는 아닙니다. 자세한 사용법은 [ZeosLib 포럼](https://zeoslib.sourceforge.io/)에 있습니다.

## 설치

아띠 스튜디오에서 프로젝트를 열고 **Project > Manage Packages...**에서 `saaksin/zeoslib`를 찾아 설치합니다. 터미널에서는 이렇게 합니다.

```sh
arti add saaksin/zeoslib
```

폼에 놓고 쓰려면 **Component > Install Packages**의 **Add from GitHub...**에서 `saaksin/zeoslib`를 더합니다. 팔레트에 **Zeos Access** 쪽이 생깁니다.

## 사용 예

```pascal
uses
  ZConnection, ZDataset;

var
  Connection: TZConnection;
  Query: TZQuery;
begin
  Connection := TZConnection.Create(nil);
  try
    Connection.Protocol := 'postgresql';
    Connection.HostName := 'localhost';
    Connection.Database := 'shop';
    Connection.User := 'shop';
    Connection.Password := GetEnvironmentVariable('SHOP_PASSWORD');
    Connection.ClientCodepage := 'UTF8';
    Connection.Connect;

    Query := TZQuery.Create(Connection);
    Query.Connection := Connection;
    Query.SQL.Text := 'select name from customers where city = :city';
    Query.ParamByName('city').AsString := '서울';
    Query.Open;
    while not Query.EOF do
    begin
      WriteLn(Query.FieldByName('name').AsString);
      Query.Next;
    end;
  finally
    Connection.Free;
  end;
end;
```

문자열은 UTF-8입니다. `ClientCodepage`에 아래 값을 적으면 한글과 이모지가 그대로 오갑니다. 화면이 없는 프로그램은 시작할 때 `SetMultiByteConversionCodePage(CP_UTF8)`을 부르고, 리눅스에서는 `uses`에 `cwstring`을 적습니다.

| 데이터베이스 | `Protocol` | `ClientCodepage` | 리눅스의 라이브러리 |
| --- | --- | --- | --- |
| PostgreSQL | `postgresql` | `UTF8` | `libpq.so.5` |
| MariaDB | `mariadb` | `utf8mb4` | `libmariadb.so.3` |
| MySQL | `mysql` | `utf8mb4` | `libmysqlclient.so.21` |
| SQLite | `sqlite` | 적지 않음 | `libsqlite3.so.0` |
| Firebird | `firebird` | `UTF8` | `libfbclient.so.2` |

그 밖에 Oracle, SQL Server, Sybase, ODBC 등의 유닛도 들어 있지만 이 패키지에서 시험하지 않았습니다. ADO와 OLE DB는 윈도우에서만 됩니다.

### 라이브러리를 찾지 못할 때

`LibraryLocation`에 파일을 적습니다. 다음은 자동으로 찾지 못합니다.

- 리눅스에서 개발용 패키지 없이 설치한 MariaDB: `libmariadb.so.3`
- Mac에서 Homebrew로 설치한 라이브러리: PostgreSQL은 `/opt/homebrew/opt/libpq/lib/libpq.dylib`, MariaDB는 `/opt/homebrew/opt/mariadb-connector-c/lib/libmariadb.dylib`

SQLite는 macOS에 들어 있는 것을 씁니다.

### 실수의 자릿수

MariaDB와 MySQL에서는 `AsFloat`로 넣은 값이 15자리까지만 저장됩니다. 금액처럼 정확해야 하는 값은 `decimal` 열에 `AsFMTBCD`로 넣고, 실수의 모든 자리가 필요하면 `Connection.Properties`에 `MinExecCountBeforePrepare=0`을 더합니다.

### 아주 긴 목록

`TZPageSource`는 아띠 스튜디오의 `TPagedQuery`가 ZeosLib의 접속으로 필요한 쪽만 읽게 합니다. 수백만 행도 첫 화면이 바로 나옵니다. 팔레트의 **Zeos Access** 쪽에 있고, `Connection`과 `TableName`(또는 `SQL`)을 정해 `TPagedQuery.Source`에 연결합니다. 사용법은 아띠 스튜디오의 `docs/paging.md`에 있습니다.

`ZPageSource` 유닛은 `Data.Paging.Sql`이 있는 아띠 스튜디오가 필요합니다. 나머지 유닛은 이 유닛을 쓰지 않습니다. SQLite의 `decimal` 열은 ZeosLib가 실수로 읽습니다.

## 원본과 다른 점

- 파일 이름을 소문자로 바꿨습니다. 원본은 유닛 이름의 대소문자가 파일과 다른 곳이 있어 리눅스에서 컴파일되지 않습니다.
- `src/ZeosLazarus.inc`: Free Pascal 3.2.4에 새로 생긴 필드 형식을 알게 했습니다. 원본은 3.2.4에서 컴파일되지 않습니다.
- `src/component/zabstractrodataset.pas`: Free Pascal 3.3.1에 새로 생긴 필드 형식(`ftTimeStampOffset`)을 알게 했습니다.
- `TZConnectionGroup`: 폼에 저장한 사용자와 암호가 깨지지 않게, 16진수로 적습니다. 원본처럼 간단히 가리는 것일 뿐 암호화가 아니므로, 실제 암호는 폼에 저장하지 마세요. 예전 형식도 읽습니다.
- `TZParam.AsBlob`: Free Pascal에서 값을 넣고 실행하면 프로그램이 멈추던 문제를 고쳤습니다.
- `arti/zpagesource.pas`: 이 패키지에서 더한 유닛입니다.
- `design/ZComponent.dcr`: 팔레트 아이콘을 아띠 스튜디오의 모양으로 새로 그렸습니다. 오른쪽 위의 Z가 ZeosLib의 표시입니다.
- `design/zeosartireg.pas`: 원본의 `ZComponentReg` 대신 아띠 스튜디오의 팔레트에 컴포넌트를 등록합니다. `Protocol`, `TableName`, `StoredProcName`은 목록에서 고를 수 있습니다. 표와 프로시저의 목록은 접속해 있을 때만 나옵니다.

고친 줄에는 `Changed for Arti Studio`와 날짜가 적혀 있고, 모두 `scripts/arti.patch`에 있습니다. 다음은 뺐습니다.

- Delphi와 Lazarus의 IDE에서만 쓰는 속성 편집기
- `ZMethodInThread`: 원본의 Lazarus 패키지에 없고 리눅스에서 컴파일되지 않습니다.
- `webservice`: 원본의 프록시 서버 프로그램

## 버전

버전은 원본과 같습니다. 이 패키지에서만 고친 것이 있으면 마지막 자리를 올립니다. 원본의 새 버전을 가져올 때는 이렇게 합니다.

```sh
scripts/update.sh 8.0.0
git diff
tests/run.sh
```

팔레트 아이콘의 원본은 `design/icons`의 SVG입니다. 고친 다음 `scripts/icons.py`로 `design/ZComponent.dcr`을 만듭니다.

## 시험

Free Pascal 3.2.4나 3.3.1이 필요합니다. 모든 유닛을 아띠 스튜디오와 같은 옵션으로 컴파일하고, SQLite 파일에 한글, 소수, 날짜, BLOB을 쓰고 다시 읽습니다. 다른 데이터베이스는 `ZEOS_TESTS`에 적으면 함께 시험합니다([형식](tests/ZeosTests.dpr)). `ARTI_STUDIO`에 아띠 스튜디오의 소스 폴더를 적으면 팔레트 등록과 `TZPageSource`도 시험합니다. 리눅스에서도 됩니다.

```sh
tests/run.sh
```

## 라이선스

원본과 같은 수정된 LGPL 2입니다. 링크 예외가 있어, 이 유닛을 쓰는 프로그램의 라이선스는 자유롭게 정할 수 있고 소스를 공개하지 않아도 됩니다. 이 유닛을 고쳐서 배포하면 고친 소스를 공개해야 합니다.

| 파일 | 내용 |
| --- | --- |
| [COPYING.ZEOS.txt](COPYING.ZEOS.txt) | 링크 예외 |
| [COPYING.LGPL.txt](COPYING.LGPL.txt) | LGPL 전문 |

`src/core/zfastcode.pas`에는 FastCode 프로젝트에서 온 부분이 있고, 그 부분의 라이선스(MPL 1.1과 zlib 계열)는 그 파일에 적혀 있습니다. 아띠 스튜디오의 옵션에서는 컴파일되지 않습니다.

ZeosLib의 저작권은 Zeos Development Group에 있습니다. 이 저장소에서 더한 파일도 같은 라이선스입니다.
