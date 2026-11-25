unit Infrastructure.CngCrypto;

interface

uses
  System.SysUtils;

function Pbkdf2Sha256(const Password, Salt: TBytes; const Iterations,
  OutputLength: Cardinal): TBytes;
function EncryptAes256Gcm(const Plaintext, Password: TBytes): TBytes;
function DecryptAes256Gcm(const Package, Password: TBytes): TBytes;

implementation

const
  BCRYPT_AES_ALGORITHM = 'AES';
  BCRYPT_SHA256_ALGORITHM = 'SHA256';
  BCRYPT_CHAINING_MODE = 'ChainingMode';
  BCRYPT_CHAIN_MODE_GCM = 'ChainingModeGCM';
  BCRYPT_OBJECT_LENGTH = 'ObjectLength';
  BCRYPT_USE_SYSTEM_PREFERRED_RNG = $00000002;
  BCRYPT_ALG_HANDLE_HMAC_FLAG = $00000008;
  STATUS_SUCCESS = 0;
  SaltLength = 16;
  NonceLength = 12;
  TagLength = 16;
  KeyLength = 32;
  PbkdfIterations = 200000;

type
  NTSTATUS = LongInt;
  ULONG = Cardinal;
  BCRYPT_ALG_HANDLE = Pointer;
  BCRYPT_KEY_HANDLE = Pointer;
  PULONG = ^ULONG;
  BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO = record
    cbSize: ULONG;
    dwInfoVersion: ULONG;
    pbNonce: PByte;
    cbNonce: ULONG;
    pbAuthData: PByte;
    cbAuthData: ULONG;
    pbTag: PByte;
    cbTag: ULONG;
    pbMacContext: PByte;
    cbMacContext: ULONG;
    cbAAD: ULONG;
    cbData: UInt64;
    dwFlags: ULONG;
  end;

function BCryptOpenAlgorithmProvider(out Handle: BCRYPT_ALG_HANDLE;
  AlgorithmId, ImplementationName: PWideChar; Flags: ULONG): NTSTATUS; stdcall;
  external 'bcrypt.dll';
function BCryptCloseAlgorithmProvider(Handle: BCRYPT_ALG_HANDLE;
  Flags: ULONG): NTSTATUS; stdcall; external 'bcrypt.dll';
function BCryptGetProperty(ObjectHandle: Pointer; PropertyName: PWideChar;
  Output: PByte; OutputLength: ULONG; ResultLength: PULONG;
  Flags: ULONG): NTSTATUS; stdcall; external 'bcrypt.dll';
function BCryptSetProperty(ObjectHandle: Pointer; PropertyName: PWideChar;
  Input: PByte; InputLength, Flags: ULONG): NTSTATUS; stdcall;
  external 'bcrypt.dll';
function BCryptGenerateSymmetricKey(Algorithm: BCRYPT_ALG_HANDLE;
  out Key: BCRYPT_KEY_HANDLE; KeyObject: PByte; KeyObjectLength: ULONG;
  Secret: PByte; SecretLength, Flags: ULONG): NTSTATUS; stdcall;
  external 'bcrypt.dll';
function BCryptDestroyKey(Key: BCRYPT_KEY_HANDLE): NTSTATUS; stdcall;
  external 'bcrypt.dll';
function BCryptEncrypt(Key: BCRYPT_KEY_HANDLE; Input: PByte; InputLength: ULONG;
  PaddingInfo: Pointer; IV: PByte; IVLength: ULONG; Output: PByte;
  OutputLength: ULONG; ResultLength: PULONG; Flags: ULONG): NTSTATUS; stdcall;
  external 'bcrypt.dll';
function BCryptDecrypt(Key: BCRYPT_KEY_HANDLE; Input: PByte; InputLength: ULONG;
  PaddingInfo: Pointer; IV: PByte; IVLength: ULONG; Output: PByte;
  OutputLength: ULONG; ResultLength: PULONG; Flags: ULONG): NTSTATUS; stdcall;
  external 'bcrypt.dll';
function BCryptDeriveKeyPBKDF2(Prf: BCRYPT_ALG_HANDLE; Password: PByte;
  PasswordLength: ULONG; Salt: PByte; SaltLength: ULONG; IterationCount: UInt64;
  DerivedKey: PByte; DerivedKeyLength, Flags: ULONG): NTSTATUS; stdcall;
  external 'bcrypt.dll';
function BCryptGenRandom(Algorithm: BCRYPT_ALG_HANDLE; Buffer: PByte;
  Length, Flags: ULONG): NTSTATUS; stdcall; external 'bcrypt.dll';

procedure CheckStatus(const Status: NTSTATUS; const Operation: string);
begin
  if Status <> STATUS_SUCCESS then
    raise Exception.CreateFmt('CNG %s failed (0x%.8x).', [Operation, Cardinal(Status)]);
end;

function BytePtr(const Value: TBytes): PByte;
begin
  if Length(Value) = 0 then Result := nil else Result := @Value[0];
end;

function Pbkdf2Sha256(const Password, Salt: TBytes; const Iterations,
  OutputLength: Cardinal): TBytes;
var
  Algorithm: BCRYPT_ALG_HANDLE;
begin
  if (Iterations = 0) or (OutputLength = 0) then
    raise EArgumentException.Create('PBKDF2 parameters must be positive.');
  SetLength(Result, OutputLength);
  Algorithm := nil;
  CheckStatus(BCryptOpenAlgorithmProvider(Algorithm, BCRYPT_SHA256_ALGORITHM,
    nil, BCRYPT_ALG_HANDLE_HMAC_FLAG), 'open SHA-256');
  try
    CheckStatus(BCryptDeriveKeyPBKDF2(Algorithm, BytePtr(Password), Length(Password),
      BytePtr(Salt), Length(Salt), Iterations, BytePtr(Result), Length(Result), 0),
      'PBKDF2-SHA256');
  finally
    BCryptCloseAlgorithmProvider(Algorithm, 0);
  end;
end;

procedure FillRandom(var Buffer: TBytes);
begin
  CheckStatus(BCryptGenRandom(nil, BytePtr(Buffer), Length(Buffer),
    BCRYPT_USE_SYSTEM_PREFERRED_RNG), 'random generation');
end;

procedure InitAuthInfo(var Info: BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO;
  const Nonce, Tag: TBytes);
begin
  FillChar(Info, SizeOf(Info), 0);
  Info.cbSize := SizeOf(Info);
  Info.dwInfoVersion := 1;
  Info.pbNonce := BytePtr(Nonce);
  Info.cbNonce := Length(Nonce);
  Info.pbTag := BytePtr(Tag);
  Info.cbTag := Length(Tag);
end;

function CryptAesGcm(const Input, KeyBytes, Nonce, Tag: TBytes;
  const Encrypting: Boolean): TBytes;
var
  Algorithm: BCRYPT_ALG_HANDLE;
  Key: BCRYPT_KEY_HANDLE;
  ObjectLength, BytesDone: ULONG;
  KeyObject: TBytes;
  Info: BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO;
  ChainingMode: TBytes;
begin
  Algorithm := nil;
  Key := nil;
  CheckStatus(BCryptOpenAlgorithmProvider(Algorithm, BCRYPT_AES_ALGORITHM, nil, 0),
    'open AES');
  try
    ChainingMode := TEncoding.Unicode.GetBytes(BCRYPT_CHAIN_MODE_GCM + #0);
    CheckStatus(BCryptSetProperty(Algorithm, BCRYPT_CHAINING_MODE,
      @ChainingMode[0], Length(ChainingMode), 0), 'set AES-GCM mode');
    ObjectLength := 0;
    CheckStatus(BCryptGetProperty(Algorithm, BCRYPT_OBJECT_LENGTH, @ObjectLength,
      SizeOf(ObjectLength), @BytesDone, 0), 'get AES key object size');
    SetLength(KeyObject, ObjectLength);
    CheckStatus(BCryptGenerateSymmetricKey(Algorithm, Key, BytePtr(KeyObject),
      Length(KeyObject), BytePtr(KeyBytes), Length(KeyBytes), 0),
      'generate AES key');
    try
      SetLength(Result, Length(Input));
      InitAuthInfo(Info, Nonce, Tag);
      if Encrypting then
        CheckStatus(BCryptEncrypt(Key, BytePtr(Input), Length(Input), @Info,
          BytePtr(Nonce), Length(Nonce), BytePtr(Result), Length(Result),
          @BytesDone, 0), 'AES-GCM encrypt')
      else
        CheckStatus(BCryptDecrypt(Key, BytePtr(Input), Length(Input), @Info,
          BytePtr(Nonce), Length(Nonce), BytePtr(Result), Length(Result),
          @BytesDone, 0), 'AES-GCM decrypt');
      SetLength(Result, BytesDone);
    finally
      BCryptDestroyKey(Key);
    end;
  finally
    BCryptCloseAlgorithmProvider(Algorithm, 0);
  end;
end;

function EncryptAes256Gcm(const Plaintext, Password: TBytes): TBytes;
var
  Salt, Nonce, Key, Tag, Ciphertext: TBytes;
begin
  SetLength(Salt, SaltLength);
  SetLength(Nonce, NonceLength);
  SetLength(Tag, TagLength);
  FillRandom(Salt);
  FillRandom(Nonce);
  Key := Pbkdf2Sha256(Password, Salt, PbkdfIterations, KeyLength);
  Ciphertext := CryptAesGcm(Plaintext, Key, Nonce, Tag, True);
  Result := Salt + Nonce + Tag + Ciphertext;
end;

function DecryptAes256Gcm(const Package, Password: TBytes): TBytes;
var
  Salt, Nonce, Tag, Ciphertext, Key: TBytes;
begin
  if Length(Package) < SaltLength + NonceLength + TagLength then
    raise EArgumentException.Create('CNG package is truncated.');
  Salt := Copy(Package, 0, SaltLength);
  Nonce := Copy(Package, SaltLength, NonceLength);
  Tag := Copy(Package, SaltLength + NonceLength, TagLength);
  Ciphertext := Copy(Package, SaltLength + NonceLength + TagLength, MaxInt);
  Key := Pbkdf2Sha256(Password, Salt, PbkdfIterations, KeyLength);
  Result := CryptAesGcm(Ciphertext, Key, Nonce, Tag, False);
end;

end.
