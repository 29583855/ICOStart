program CngCryptoSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  Infrastructure.CngCrypto in 'src\Infrastructure\Infrastructure.CngCrypto.pas';

function HexToBytes(const S: string): TBytes;
var
  I: Integer;
begin
  if Odd(Length(S)) then
    raise Exception.Create('Odd hex length');
  SetLength(Result, Length(S) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(S, I * 2 + 1, 2));
end;

function BytesEqual(const A, B: TBytes): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  if not Result then Exit;
  for I := 0 to High(A) do
    if A[I] <> B[I] then Exit(False);
end;

procedure ExpectFailure(const Package, Password: TBytes; const MessageText: string);
begin
  try
    DecryptAes256Gcm(Package, Password);
    raise Exception.Create(MessageText);
  except
    on E: Exception do
      if Pos(MessageText, E.Message) > 0 then raise;
  end;
end;

var
  Password, Salt, Expected, Derived, Plaintext, Package, Roundtrip, Tampered: TBytes;
begin
  Password := TEncoding.ASCII.GetBytes('password');
  Salt := TEncoding.ASCII.GetBytes('salt');
  Expected := HexToBytes('120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
  Derived := Pbkdf2Sha256(Password, Salt, 1, 32);
  if not BytesEqual(Derived, Expected) then
    raise Exception.Create('PBKDF2 vector mismatch');

  Plaintext := TEncoding.UTF8.GetBytes('ICOStart CNG smoke');
  Package := EncryptAes256Gcm(Plaintext, Password);
  if Length(Package) < 44 then
    raise Exception.Create('AES-GCM package header is too short');
  Roundtrip := DecryptAes256Gcm(Package, Password);
  if not BytesEqual(Roundtrip, Plaintext) then
    raise Exception.Create('AES-GCM roundtrip mismatch');

  ExpectFailure(Package, TEncoding.ASCII.GetBytes('wrong'), 'AES-GCM accepted wrong password');
  Tampered := Copy(Package, 0, Length(Package));
  Tampered[28] := Tampered[28] xor $01;
  ExpectFailure(Tampered, Password, 'AES-GCM accepted tampered package');
  ExpectFailure(Copy(Package, 0, 10), Password, 'AES-GCM accepted truncated package');

  try
    Pbkdf2Sha256(Password, Salt, 0, 32);
    raise Exception.Create('PBKDF2 accepted zero iterations');
  except
    on E: EArgumentException do ;
  end;
  Writeln('PASS');
end.
