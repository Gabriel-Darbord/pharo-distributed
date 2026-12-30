"
I am the functions of libcrypto that an encrypted connection needs: a key made from a secret, a certificate, buffers in memory, and the text of an error.

	DsLibCrypto uniqueInstance firstErrorText

Each of my methods is one function of C, unless its comment says more. Who sends me a message holds OpenSSL with DsOpenSSL class>>critical:.
"
Class {
	#name : 'DsLibCrypto',
	#superclass : 'DsOpenSSL',
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'certificates' }
DsLibCrypto >> addCommonName: aString to: name [
	"The type 0x1001 is that of ASCII text."

	^ self ffiCall: #( int X509_NAME_add_entry_by_txt #( void * name , String 'CN' , int 16r1001 , String aString , int -1 , int -1 , int 0 ) )
]

{ #category : 'accessing' }
DsLibCrypto >> baseName [

	^ 'libcrypto'
]

{ #category : 'certificates' }
DsLibCrypto >> beginOf: certificate [

	^ self ffiCall: #( void * X509_getm_notBefore #( void * certificate ) )
]

{ #category : 'errors' }
DsLibCrypto >> clearErrors [

	^ self ffiCall: #( void ERR_clear_error #( ) )
]

{ #category : 'certificates' }
DsLibCrypto >> endOf: certificate [

	^ self ffiCall: #( void * X509_getm_notAfter #( void * certificate ) )
]

{ #category : 'certificates' }
DsLibCrypto >> freeCertificate: certificate [

	^ self ffiCall: #( void X509_free #( void * certificate ) )
]

{ #category : 'keys' }
DsLibCrypto >> freeKey: key [

	^ self ffiCall: #( void EVP_PKEY_free #( void * key ) )
]

{ #category : 'buffers' }
DsLibCrypto >> memoryMethod [

	^ self ffiCall: #( void * BIO_s_mem #( ) )
]

{ #category : 'buffers' }
DsLibCrypto >> newBuffer [

	^ self newBuffer: self memoryMethod
]

{ #category : 'buffers' }
DsLibCrypto >> newBuffer: method [

	^ self ffiCall: #( void * BIO_new #( void * method ) )
]

{ #category : 'certificates' }
DsLibCrypto >> newCertificate [

	^ self ffiCall: #( void * X509_new #( ) )
]

{ #category : 'keys' }
DsLibCrypto >> newKeyFrom: bytes [
	"An Ed25519 key, which is any 32 bytes. Its number in OpenSSL is 1087."

	^ self ffiCall: #( void * EVP_PKEY_new_raw_private_key #( int 1087 , NULL , void * bytes , size_t 32 ) )
]

{ #category : 'errors' }
DsLibCrypto >> nextError [
	"The oldest, or 0."

	^ self ffiCall: #( ulong ERR_get_error #( ) )
]

{ #category : 'buffers' }
DsLibCrypto >> read: buffer into: bytes count: count [

	^ self ffiCall: #( int BIO_read #( void * buffer , void * bytes , int count ) )
]

{ #category : 'certificates' }
DsLibCrypto >> serialNumberOf: certificate [

	^ self ffiCall: #( void * X509_get_serialNumber #( void * certificate ) )
]

{ #category : 'certificates' }
DsLibCrypto >> setIssuer: name certificate: certificate [

	^ self ffiCall: #( int X509_set_issuer_name #( void * certificate , void * name ) )
]

{ #category : 'certificates' }
DsLibCrypto >> setKey: key certificate: certificate [

	^ self ffiCall: #( int X509_set_pubkey #( void * certificate , void * key ) )
]

{ #category : 'certificates' }
DsLibCrypto >> setNumber: holder to: number [

	^ self ffiCall: #( int ASN1_INTEGER_set #( void * holder , long number ) )
]

{ #category : 'certificates' }
DsLibCrypto >> setTime: holder to: aString [

	^ self ffiCall: #( int ASN1_TIME_set_string #( void * holder , String aString ) )
]

{ #category : 'certificates' }
DsLibCrypto >> setVersion: version certificate: certificate [

	^ self ffiCall: #( int X509_set_version #( void * certificate , long version ) )
]

{ #category : 'certificates' }
DsLibCrypto >> sign: certificate with: key [
	"Answer the size of the signature. A key of this kind brings its own digest."

	^ self ffiCall: #( int X509_sign #( void * certificate , void * key , NULL ) )
]

{ #category : 'buffers' }
DsLibCrypto >> sizeOf: buffer [
	"How many bytes nobody has read yet."

	^ self ffiCall: #( size_t BIO_ctrl_pending #( void * buffer ) )
]

{ #category : 'keys' }
DsLibCrypto >> stretch: secret size: secretSize salt: salt size: saltSize cost: cost blockSize: blockSize parallel: parallel memory: memory into: key size: keySize [
	"scrypt (RFC 7914)."

	^ self ffiCall: #( int EVP_PBE_scrypt #( void * secret , size_t secretSize , void * salt , size_t saltSize , uint64 cost , uint64 blockSize , uint64 parallel , uint64 memory , void * key , size_t keySize ) )
]

{ #category : 'certificates' }
DsLibCrypto >> subjectOf: certificate [

	^ self ffiCall: #( void * X509_get_subject_name #( void * certificate ) )
]

{ #category : 'errors' }
DsLibCrypto >> textOfError: error [

	^ self ffiCall: #( String ERR_reason_error_string #( ulong error ) )
]

{ #category : 'certificates' }
DsLibCrypto >> trust: certificate in: store [

	^ self ffiCall: #( int X509_STORE_add_cert #( void * store , void * certificate ) )
]

{ #category : 'buffers' }
DsLibCrypto >> write: buffer from: bytes count: count [

	^ self ffiCall: #( int BIO_write #( void * buffer , void * bytes , int count ) )
]
