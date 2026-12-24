"
I test connections that are encrypted: who is let in, what can be seen on the network, and what happens when somebody changes it there.

The listener of my tests sends back each frame that it gets.
"
Class {
	#name : 'DsEncryptionTest',
	#superclass : 'TestCase',
	#instVars : [
		'listener',
		'relay',
		'connections',
		'received'
	],
	#category : 'Distributed-Tests-Network',
	#package : 'Distributed-Tests',
	#tag : 'Network'
}

{ #category : 'helpers' }
DsEncryptionTest >> assertRefusedAfter: aBlock [
	"The block changes one record on its way. Both sides end the connection, and nothing of the frame arrives."

	| connection |
	connection := self join.
	relay onNextDataDo: aBlock.
	self
		should: [
				connection send: #task id: 1 bytes: (ByteArray new: 30000).
				connection nextFrame ]
		raise: ConnectionClosed.
	self assert: (self waitForRefusal includesSubstring: 'What came was changed on its way').
	self assertEmpty: received
]

{ #category : 'helpers' }
DsEncryptionTest >> connect [
	"Through the relay."

	^ connections add: (DsConnection to: #[ 127 0 0 1 ] port: relay port timeout: 5)
]

{ #category : 'helpers' }
DsEncryptionTest >> echo: aConnection [

	connections add: aConnection.
	[
		| frame |
		frame := aConnection nextFrame.
		received add: frame.
		aConnection send: frame kind id: frame id bytes: frame bytes ] repeat
]

{ #category : 'helpers' }
DsEncryptionTest >> handshake [

	^ DsTlsHandshake secret: self secret
]

{ #category : 'helpers' }
DsEncryptionTest >> join [

	| connection |
	connection := self connect.
	self handshake join: connection as: 'send' name: 'worker'.
	^ connection
]

{ #category : 'helpers' }
DsEncryptionTest >> marker [

	^ 'these words must not be seen on the network'
]

{ #category : 'helpers' }
DsEncryptionTest >> secret [

	^ 'a secret of the tests, long enough'
]

{ #category : 'running' }
DsEncryptionTest >> setUp [

	super setUp.
	connections := OrderedCollection new.
	received := OrderedCollection new.
	listener := DsListener
		            address: #[ 127 0 0 1 ]
		            port: 0
		            handshake: self handshake
		            do: [ :connection :role :name | self echo: connection ].
	relay := DsTestRelay to: listener port
]

{ #category : 'running' }
DsEncryptionTest >> tearDown [

	relay ifNotNil: [ relay stop ].
	listener ifNotNil: [ listener stop ].
	connections ifNotNil: [ connections do: [ :each | each close ] ].
	super tearDown
]

{ #category : 'tests' }
DsEncryptionTest >> testChangedAnswer [
	"The side that connected sees it too, and says why."

	| connection |
	connection := self join.
	connection send: #task id: 1.
	connection nextFrame.
	relay onNextDataDo: [ :request |
			relay onNextDataDo: [ :record |
					record at: 500 put: ((record at: 500) bitXor: 1).
					{ record } ].
			{ request } ].
	connection send: #task id: 1 bytes: (ByteArray new: 10000).
	self
		should: [ connection nextFrame ]
		raise: DsTlsFailure
		whoseDescriptionIncludes: 'What came was changed on its way'
		description: 'It says why'.
	self should: [ connection nextFrame ] raise: ConnectionClosed
]

{ #category : 'tests' }
DsEncryptionTest >> testChangedByte [

	self assertRefusedAfter: [ :record |
			record at: 500 put: ((record at: 500) bitXor: 1).
			{ record } ]
]

{ #category : 'tests' }
DsEncryptionTest >> testClosedConnectionHasNoSession [

	| connection |
	connection := self join.
	connection
		close;
		close.
	self should: [ connection nextFrame ] raise: ConnectionClosed.
	self should: [ connection send: #task id: 1 ] raise: ConnectionClosed
]

{ #category : 'tests' }
DsEncryptionTest >> testFramesOfEachSizeComeAsSent [

	| connection |
	connection := self join.
	#( 0 1 16384 20000 65536 3000000 ) doWithIndex: [ :size :index |
			| bytes frame |
			bytes := (ByteArray new: size) collectWithIndex: [ :each :place | place \\ 251 ].
			connection send: #result id: index bytes: bytes.
			frame := connection nextFrame.
			self assert: frame id equals: index.
			self assert: frame bytes equals: bytes ]
]

{ #category : 'tests' }
DsEncryptionTest >> testHandleOfAnotherSessionIsNotFreed [
	"The address means nothing in a copy of the image: a library that is asked to free it would harm this process."

	| handle |
	handle := DsOpenSSLHandle
		          on: ExternalAddress null
		          library: nil
		          selector: #freeSession:
		          owner: self.
	handle instVarNamed: #session put: Object new.
	self assert: handle isFree.
	handle free
]

{ #category : 'tests' }
DsEncryptionTest >> testKeyIsRenewed [
	"After very many bytes. The other side follows."

	| connection |
	connection := self join.
	3 timesRepeat: [
			connection output session instVarNamed: #bytesUnderKey put: DsTlsSession bytesForOneKey.
			connection send: #result id: 1 bytes: (ByteArray new: 100000 withAll: 7).
			self assert: connection nextFrame bytes equals: (ByteArray new: 100000 withAll: 7) ]
]

{ #category : 'tests' }
DsEncryptionTest >> testListenerThatDoesNotEncryptIsRefused [

	| plain |
	plain := DsListener
		         address: #[ 127 0 0 1 ]
		         port: 0
		         secret: self secret
		         do: [ :connection :role :name |  ].
	[
		self
			should: [
			self handshake join: (connections add: (DsConnection to: #[ 127 0 0 1 ] port: plain port timeout: 5)) as: 'send' name: 'worker' ]
			raise: DsRefused
			whoseDescriptionIncludes: 'does not encrypt'
			description: 'It says why' ] ensure: [ plain stop ]
]

{ #category : 'tests' }
DsEncryptionTest >> testMissingRecord [

	self assertRefusedAfter: [ :record | #(  ) ]
]

{ #category : 'tests' }
DsEncryptionTest >> testNoCertificateIsRefused [

	self connect encryptWith: DsStrangerContext withoutCertificate listens: false.
	self assert: (self waitForRefusal includesSubstring: 'shows no certificate')
]

{ #category : 'tests' }
DsEncryptionTest >> testNoEncryptionIsRefused [

	| connection |
	connection := connections add: (DsConnection to: #[ 127 0 0 1 ] port: listener port timeout: 5).
	connection send: #answer id: 1 bytes: (ByteArray new: 100).
	self assert: (self waitForRefusal includesSubstring: 'does not encrypt').
	self should: [ connection nextFrame ] raise: ConnectionClosed
]

{ #category : 'tests' }
DsEncryptionTest >> testNothingCanBeReadOnTheNetwork [

	| connection seen |
	connection := self join.
	connection send: #task id: 1 bytes: self marker asByteArray.
	self assert: connection nextFrame bytes equals: self marker asByteArray.
	seen := relay seen asString.
	self assert: seen size > self marker size.
	{
		self marker.
		self secret.
		'worker' } do: [ :each | self deny: (seen includesSubstring: each) ]
]

{ #category : 'tests' }
DsEncryptionTest >> testOldProtocolIsRefused [
	"TLS 1.2, with the right secret."

	self
		should: [ self connect encryptWith: (DsStrangerContext secret: self secret asByteArray upTo: 16r0303) listens: false ]
		raise: DsTlsFailure.
	self assert: (self waitForRefusal includesSubstring: 'does not speak TLS 1.3')
]

{ #category : 'tests' }
DsEncryptionTest >> testOtherSecretIsRefused [

	self
		should: [ (DsTlsHandshake secret: self secret , '.') join: self connect as: 'send' name: 'stranger' ]
		raise: DsRefused
		whoseDescriptionIncludes: 'does not know the secret'
		description: 'It says why'.
	self assert: (self waitForRefusal includesSubstring: 'does not know the secret')
]

{ #category : 'tests' }
DsEncryptionTest >> testProtocolAndCipher [

	| session |
	session := self join output session.
	self assert: session protocol equals: 'TLSv1.3'.
	self assert: session cipher equals: 'TLS_AES_256_GCM_SHA384'
]

{ #category : 'tests' }
DsEncryptionTest >> testRepeatedRecord [

	self assertRefusedAfter: [ :record |
			{
				record.
				record } ]
]

{ #category : 'tests' }
DsEncryptionTest >> testStrangerWithAnotherCertificateIsRefused [
	"One who does not look at the certificate of the listener does not get further."

	self connect encryptWith: (DsStrangerContext secret: 'another secret, long enough' asByteArray upTo: 16r0304) listens: false.
	self assert: (self waitForRefusal includesSubstring: 'does not know the secret')
]

{ #category : 'helpers' }
DsEncryptionTest >> waitForRefusal [
	"The listener writes it down in its own process. Answer its text."

	| end |
	end := DateAndTime now + 5 seconds.
	[ listener refusals isEmpty and: [ DateAndTime now < end ] ] whileTrue: [ 10 milliSeconds wait ].
	self assert: listener refusals size equals: 1.
	^ listener refusals first
]
