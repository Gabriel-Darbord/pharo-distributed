Extension { #name : 'H2LibCrypto' }

{ #category : '*Distributed' }
H2LibCrypto >> addCommonName: aString to: name [
	"The type 0x1001 is that of ASCII text."

	^ self ffiCall: #( int X509_NAME_add_entry_by_txt #( void * name , String 'CN' , int 16r1001 , String aString , int -1 , int -1 , int 0 ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> beginOf: certificate [

	^ self ffiCall: #( void * X509_getm_notBefore #( void * certificate ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> endOf: certificate [

	^ self ffiCall: #( void * X509_getm_notAfter #( void * certificate ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> newCertificate [

	^ self ffiCall: #( void * X509_new #( ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> newKeyFrom: bytes [
	"An Ed25519 key, which is any 32 bytes. Its number in OpenSSL is 1087."

	^ self ffiCall: #( void * EVP_PKEY_new_raw_private_key #( int 1087 , NULL , void * bytes , size_t 32 ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> serialNumberOf: certificate [

	^ self ffiCall: #( void * X509_get_serialNumber #( void * certificate ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> setIssuer: name certificate: certificate [

	^ self ffiCall: #( int X509_set_issuer_name #( void * certificate , void * name ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> setKey: key certificate: certificate [

	^ self ffiCall: #( int X509_set_pubkey #( void * certificate , void * key ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> setNumber: holder to: number [

	^ self ffiCall: #( int ASN1_INTEGER_set #( void * holder , long number ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> setTime: holder to: aString [

	^ self ffiCall: #( int ASN1_TIME_set_string #( void * holder , String aString ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> setVersion: version certificate: certificate [

	^ self ffiCall: #( int X509_set_version #( void * certificate , long version ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> sign: certificate with: key [
	"Answer the size of the signature. A key of this kind brings its own digest."

	^ self ffiCall: #( int X509_sign #( void * certificate , void * key , NULL ) )
]

{ #category : '*Distributed' }
H2LibCrypto >> stretch: secret size: secretSize salt: salt size: saltSize cost: cost blockSize: blockSize parallel: parallel memory: memory into: key size: keySize [
	"scrypt (RFC 7914)."

	^ self ffiCall: #( int EVP_PBE_scrypt #( void * secret , size_t secretSize , void * salt , size_t saltSize , uint64 cost , uint64 blockSize , uint64 parallel , uint64 memory , void * key , size_t keySize ) )
]
