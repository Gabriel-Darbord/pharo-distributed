"
I am one side of TLS on one connection. I only compute and never touch the network: a DsSecureSocket gives me what came, and sends what I made.

	session := context newSessionThatListens: false.
	session handshake. ""false: the other side has to answer first""
	count := session takeOutputInto: buffer.
	session receive: bytes count: bytes size

Once handshake answers true, encrypt:count: and decryptInto: do the work.

OpenSSL works for me with two buffers in memory in the place of a socket. A process may encrypt while another one decrypts. After a failure I signal the same DsTlsFailure each time, and once I am freed, ConnectionClosed.
"
Class {
	#name : 'DsTlsSession',
	#superclass : 'Object',
	#instVars : [
		'handle',
		'input',
		'output',
		'isEstablished',
		'failure',
		'bytesUnderKey',
		'isDrained'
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

	^ self new
		  setContext: aDsTlsContext listens: aBoolean;
		  yourself
]

{ #category : 'private' }
DsTlsSession >> attempt: aBlock [
	"Answer what the block does when it is more than 0. Otherwise find out why at once, before another connection uses OpenSSL."

	| result |
	failure ifNil: [
			result := self whileOpen: [ :address |
					          self crypto clearErrors.
					          self countOf: (aBlock value: address) at: address ] ].
	failure ifNotNil: [ DsTlsFailure signal: failure ].
	^ result
]

{ #category : 'accessing' }
DsTlsSession >> cipher [

	^ self whileOpen: [ :address | self ssl cipherOf: address ]
]

{ #category : 'private' }
DsTlsSession >> countOf: result at: address [

	| needsMore |
	needsMore := 2.
	result > 0 ifTrue: [ ^ result ].
	(self ssl errorOf: address result: result) = needsMore ifFalse: [ failure := self failureText ].
	^ 0
]

{ #category : 'private' }
DsTlsSession >> crypto [

	^ DsLibCrypto uniqueInstance
]

{ #category : 'data' }
DsTlsSession >> decryptInto: aByteArray [
	"Answer how many bytes there are, at most those of one record. 0 means that more has to come first. I remember when all that came was read, so that OpenSSL is not asked in vain after each frame. The array must have room for a whole record: OpenSSL would keep the rest where I do not see it."

	isDrained ifTrue: [ ^ 0 ].
	^ self attempt: [ :address |
			  | count |
			  count := self ssl read: address into: aByteArray count: aByteArray size.
			  isDrained := count > 0 and: [ (self crypto sizeOf: input) = 0 ].
			  count ]
]

{ #category : 'data' }
DsTlsSession >> encrypt: aByteArray count: count [

	self renewKeyAfter: count.
	self attempt: [ :address | self ssl write: address from: aByteArray count: count ]
]

{ #category : 'private' }
DsTlsSession >> failureText [
	"The last bits of an error are its reason, with the same numbers in each version of OpenSSL. What the other side tells counts from 1000."

	| error |
	error := self crypto nextError.
	^ '{1} (OpenSSL: {2})' format: {
			  (self meaningOf: (error bitAnd: 16rFFF)).
			  ((self crypto textOfError: error) ifNil: [ 'error ' , error printString ]) }
]

{ #category : 'operations' }
DsTlsSession >> free [

	handle free
]

{ #category : 'handshake' }
DsTlsSession >> handshake [
	"Answer whether it is finished. If not, the other side has to answer first."

	isEstablished ifFalse: [ isEstablished := (self attempt: [ :address | self ssl shakeHands: address ]) > 0 ].
	^ isEstablished
]

{ #category : 'initialization' }
DsTlsSession >> initialize [

	super initialize.
	isEstablished := false.
	isDrained := false.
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

	^ self whileOpen: [ :address | self ssl protocolOf: address ]
]

{ #category : 'network' }
DsTlsSession >> receive: aByteArray count: count [

	self whileOpen: [ :address |
			isDrained := false.
			self crypto write: input from: aByteArray count: count ]
]

{ #category : 'data' }
DsTlsSession >> receive: bytes count: count decryptInto: aByteArray [
	"Both at once, with one DsUndisturbed for the two locks. Answer how many bytes there are, as #decryptInto:."

	^ DsUndisturbed value: [
			  self receive: bytes count: count.
			  self decryptInto: aByteArray ]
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

	DsOpenSSL critical: [
			handle := DsOpenSSLHandle
				          on: (self ssl newSession: aDsTlsContext address)
				          library: self ssl
				          selector: #freeSession:
				          owner: self.
			input := self crypto newBuffer.
			output := self crypto newBuffer.
			self ssl setInput: input output: output session: handle address.
			aBoolean
				ifTrue: [ self ssl listen: handle address ]
				ifFalse: [ self ssl connect: handle address ] ]
]

{ #category : 'private' }
DsTlsSession >> ssl [

	^ DsLibSSL uniqueInstance
]

{ #category : 'network' }
DsTlsSession >> takeOutputInto: aByteArray [
	"Answer how many bytes are now to be sent."

	^ self whileOpen: [ :address | (self crypto read: output into: aByteArray count: aByteArray size) max: 0 ]
]

{ #category : 'private' }
DsTlsSession >> whileOpen: aBlock [
	"The error is signalled when OpenSSL is free again: what handles it can take long."

	| isOpen result |
	result := DsOpenSSL critical: [
			          isOpen := handle isFree not.
			          isOpen ifTrue: [ aBlock value: handle address ] ].
	isOpen ifFalse: [ ConnectionClosed signal: 'The connection is closed' ].
	^ result
]
