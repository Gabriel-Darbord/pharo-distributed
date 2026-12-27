"
I am one side of TLS on one connection. I only compute and never touch the network: a DsSecureSocket gives me what came, and sends what I made.

	session := context newSessionThatListens: false.
	session handshake. ""false: the other side has to answer first""
	count := session takeOutputInto: buffer.
	session receive: bytes count: bytes size

Once handshake answers true, encrypt:from:count: and decryptInto: do the work.

My superclass does most of it. I choose no protocol (ALPN), so OpenSSL never calls the image back: an image is copied while it runs. I renew the key after very many bytes, and say with a DsTlsFailure what went wrong between two machines that share a secret. Once I am freed, I signal ConnectionClosed.
"
Class {
	#name : 'DsTlsSession',
	#superclass : 'H2TLSSession',
	#instVars : [
		'listens',
		'bytesUnderKey'
	],
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'accessing' }
DsTlsSession class >> bytesForOneKey [
	"A key of AES-GCM should not encrypt more than 24 million records of 16 KB (RFC 8446, 5.5). This is four million."

	^ 1 << 36
]

{ #category : 'instance creation' }
DsTlsSession class >> context: aDsTlsContext listens: aBoolean [

	^ self basicNew
		  setContext: aDsTlsContext listens: aBoolean;
		  yourself
]

{ #category : 'private' }
DsTlsSession >> checkProtocol [
	"The two sides speak no protocol of ALPN."

	
]

{ #category : 'accessing' }
DsTlsSession >> cipher [

	^ self whileOpen: [ :address | self ssl cipherOf: address ]
]

{ #category : 'data' }
DsTlsSession >> decryptInto: aByteArray [
	"Answer how many bytes there are, at most those of one record. 0 means that more has to come first."

	| count |
	count := self decryptInto: aByteArray startingAt: 1 count: aByteArray size.
	(count = 0 and: [ self hasEnded ]) ifTrue: [ ConnectionClosed signal: 'The other side closed the connection' ].
	^ count
]

{ #category : 'data' }
DsTlsSession >> encrypt: aByteArray from: start count: count [
	"As many records as it takes."

	| size end |
	self renewKeyAfter: count.
	size := self class maxRecordSize.
	end := start + count - 1.
	start to: end by: size do: [ :next | super encrypt: aByteArray from: next count: (end - next + 1 min: size) ]
]

{ #category : 'private' }
DsTlsSession >> failureFor: error [
	"The last bits of an error are its reason, with the same numbers in each version of OpenSSL. What the other side tells counts from 1000."

	^ self failureText: ('{1} (OpenSSL: {2})' format: {
				   (self meaningOf: (error bitAnd: 16rFFF)).
				   (self crypto textOfError: error) })
]

{ #category : 'private' }
DsTlsSession >> failureText: aString [

	^ DsTlsFailure new
		  messageText: aString;
		  yourself
]

{ #category : 'private' }
DsTlsSession >> handshakeOn: address [

	^ listens
		  ifTrue: [ self ssl accept: address ]
		  ifFalse: [ self ssl connect: address ]
]

{ #category : 'initialization' }
DsTlsSession >> initialize [

	super initialize.
	bytesUnderKey := 0
]

{ #category : 'private' }
DsTlsSession >> meaningOf: reason [

	(#( 134 1042 1046 1048 1051 ) includes: reason) ifTrue: [ ^ 'The other side does not know the secret' ].
	(#( 199 1116 ) includes: reason) ifTrue: [ ^ 'The other side does not know the secret: it shows no certificate' ].
	(#( 258 1070 ) includes: reason) ifTrue: [ ^ 'The other side does not speak TLS 1.3' ].
	(#( 281 1020 ) includes: reason) ifTrue: [ ^ 'What came was changed on its way' ].
	^ isEstablished
		  ifTrue: [ 'What came is not what the other side sent' ]
		  ifFalse: [ 'The other side does not encrypt the connection as this side does' ]
]

{ #category : 'accessing' }
DsTlsSession >> protocol [

	^ self version
]

{ #category : 'private' }
DsTlsSession >> renewKeyAfter: count [

	bytesUnderKey := bytesUnderKey + count.
	bytesUnderKey > self class bytesForOneKey ifFalse: [ ^ self ].
	bytesUnderKey := count.
	self attempt: [ :address | self ssl renewKeyOf: address ]
]

{ #category : 'initialization' }
DsTlsSession >> setContext: aDsTlsContext listens: aBoolean [

	listens := aBoolean.
	self initializeContext: aDsTlsContext
]

{ #category : 'network' }
DsTlsSession >> takeOutputInto: aByteArray [
	"Answer how many bytes are now to be sent. What is lost because I was freed must not look sent."

	^ self whileOpen: [ :address | super takeOutputInto: aByteArray ]
]

{ #category : 'private' }
DsTlsSession >> whileOpen: aBlock [

	^ [ super whileOpen: aBlock ]
		  on: H2TransportError
		  do: [ :error | ConnectionClosed signal: error messageText ]
]
