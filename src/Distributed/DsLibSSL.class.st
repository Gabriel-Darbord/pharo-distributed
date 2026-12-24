"
I am the functions of libssl that an encrypted connection needs. Each of my methods is one function of C and answers what it answers.

	DsLibSSL uniqueInstance newContext

Who sends me a message holds OpenSSL with DsOpenSSL class>>critical:. The functions are those that OpenSSL 1.1.1 and 3 both have.
"
Class {
	#name : 'DsLibSSL',
	#superclass : 'DsOpenSSL',
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'accessing' }
DsLibSSL >> baseName [

	^ 'libssl'
]

{ #category : 'context' }
DsLibSSL >> certificateStoreOf: context [

	^ self ffiCall: #( void * SSL_CTX_get_cert_store #( void * context ) )
]

{ #category : 'session' }
DsLibSSL >> cipherOf: ssl [

	^ self nameOfCipher: (self currentCipherOf: ssl)
]

{ #category : 'session' }
DsLibSSL >> connect: ssl [

	^ self ffiCall: #( void SSL_set_connect_state #( void * ssl ) )
]

{ #category : 'context' }
DsLibSSL >> controlContext: context command: command number: number [

	^ self ffiCall: #( long SSL_CTX_ctrl #( void * context , int command , long number , NULL ) )
]

{ #category : 'private' }
DsLibSSL >> currentCipherOf: ssl [

	^ self ffiCall: #( void * SSL_get_current_cipher #( void * ssl ) )
]

{ #category : 'session' }
DsLibSSL >> errorOf: ssl result: result [

	^ self ffiCall: #( int SSL_get_error #( void * ssl , int result ) )
]

{ #category : 'context' }
DsLibSSL >> freeContext: context [

	^ self ffiCall: #( void SSL_CTX_free #( void * context ) )
]

{ #category : 'session' }
DsLibSSL >> freeSession: ssl [
	"Its two buffers go with it."

	^ self ffiCall: #( void SSL_free #( void * ssl ) )
]

{ #category : 'session' }
DsLibSSL >> listen: ssl [

	^ self ffiCall: #( void SSL_set_accept_state #( void * ssl ) )
]

{ #category : 'context' }
DsLibSSL >> method [

	^ self ffiCall: #( void * TLS_method #( ) )
]

{ #category : 'private' }
DsLibSSL >> nameOfCipher: cipher [

	^ self ffiCall: #( String SSL_CIPHER_get_name #( void * cipher ) )
]

{ #category : 'context' }
DsLibSSL >> newContext [

	^ self newContext: self method
]

{ #category : 'context' }
DsLibSSL >> newContext: method [

	^ self ffiCall: #( void * SSL_CTX_new #( void * method ) )
]

{ #category : 'session' }
DsLibSSL >> newSession: context [

	^ self ffiCall: #( void * SSL_new #( void * context ) )
]

{ #category : 'session' }
DsLibSSL >> protocolOf: ssl [

	^ self ffiCall: #( String SSL_get_version #( void * ssl ) )
]

{ #category : 'session' }
DsLibSSL >> read: ssl into: buffer count: count [

	^ self ffiCall: #( int SSL_read #( void * ssl , void * buffer , int count ) )
]

{ #category : 'session' }
DsLibSSL >> renewKeyOf: ssl [
	"The 0 asks the other side for nothing in return."

	^ self ffiCall: #( int SSL_key_update #( void * ssl , int 0 ) )
]

{ #category : 'context' }
DsLibSSL >> setCiphers: aString context: context [
	"Those of TLS 1.3."

	^ self ffiCall: #( int SSL_CTX_set_ciphersuites #( void * context , String aString ) )
]

{ #category : 'session' }
DsLibSSL >> setInput: input output: output session: ssl [

	^ self ffiCall: #( void SSL_set_bio #( void * ssl , void * input , void * output ) )
]

{ #category : 'context' }
DsLibSSL >> setTicketCount: count context: context [

	^ self ffiCall: #( int SSL_CTX_set_num_tickets #( void * context , size_t count ) )
]

{ #category : 'context' }
DsLibSSL >> setVerifyMode: mode context: context [

	^ self ffiCall: #( void SSL_CTX_set_verify #( void * context , int mode , NULL ) )
]

{ #category : 'session' }
DsLibSSL >> shakeHands: ssl [

	^ self ffiCall: #( int SSL_do_handshake #( void * ssl ) )
]

{ #category : 'context' }
DsLibSSL >> useCertificate: certificate context: context [

	^ self ffiCall: #( int SSL_CTX_use_certificate #( void * context , void * certificate ) )
]

{ #category : 'context' }
DsLibSSL >> useKey: key context: context [

	^ self ffiCall: #( int SSL_CTX_use_PrivateKey #( void * context , void * key ) )
]

{ #category : 'session' }
DsLibSSL >> write: ssl from: buffer count: count [

	^ self ffiCall: #( int SSL_write #( void * ssl , void * buffer , int count ) )
]
