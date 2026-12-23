"
I test who is let in by a listener, and that nothing is read as an object before.
"
Class {
	#name : 'DsHandshakeTest',
	#superclass : 'TestCase',
	#instVars : [
		'listener',
		'admitted',
		'connections'
	],
	#category : 'Distributed-Tests-Network',
	#package : 'Distributed-Tests',
	#tag : 'Network'
}

{ #category : 'private' }
DsHandshakeTest >> assertRefused: aString [
	"The listener writes the refusal down in its own process."

	| end |
	end := DateAndTime now + 5 seconds.
	[ listener refusals isEmpty and: [ DateAndTime now < end ] ] whileTrue: [ 10 milliSeconds wait ].
	self assertEmpty: admitted.
	self assert: listener refusals size equals: 1.
	self assert: (listener refusals first includesSubstring: aString)
]

{ #category : 'private' }
DsHandshakeTest >> connect [

	^ connections add: (DsConnection to: #[ 127 0 0 1 ] port: listener port timeout: 5)
]

{ #category : 'private' }
DsHandshakeTest >> pairDo: aBlock [
	"Answer a connection whose other end is given to the block, in a process of its own."

	| socket |
	socket := Socket newTCP.
	socket listenOn: 0 backlogSize: 4 interface: #[ 127 0 0 1 ].
	[
		| other |
		other := connections add: (DsConnection on: (socket waitForAcceptFor: 5 ifClosed: [ nil ] ifTimedOut: [ nil ])).
		socket closeAndDestroy.
		aBlock value: other ] fork.
	^ connections add: (DsConnection to: #[ 127 0 0 1 ] port: socket localPort timeout: 5)
]

{ #category : 'private' }
DsHandshakeTest >> secret [

	^ 'a secret of the tests, long enough'
]

{ #category : 'running' }
DsHandshakeTest >> setUp [

	super setUp.
	admitted := AtomicSharedQueue new.
	connections := OrderedCollection new.
	listener := DsListener
		            address: #[ 127 0 0 1 ]
		            port: 0
		            secret: self secret
		            do: [ :connection :role :name |
				            connections add: connection.
				            admitted nextPut: role -> name ]
]

{ #category : 'running' }
DsHandshakeTest >> tearDown [

	listener ifNotNil: [ listener stop ].
	connections ifNotNil: [ connections do: [ :each | each close ] ].
	super tearDown
]

{ #category : 'tests' }
DsHandshakeTest >> testBothKnowTheSecret [

	(DsHandshake secret: self secret) join: self connect as: 'send' name: 'worker of 1'.
	self assert: admitted next equals: 'send' -> 'worker of 1'.
	self assertEmpty: listener refusals
]

{ #category : 'tests' }
DsHandshakeTest >> testFramesOfEachSizeComeAsSent [

	| connection |
	connection := self pairDo: [ :other |
			              4 timesRepeat: [
					              | frame |
					              frame := other nextFrame.
					              other send: #data id: frame id bytes: frame bytes ] ].
	#( 0 1 20000 3000000 ) doWithIndex: [ :size :index |
			| bytes frame |
			bytes := (ByteArray new: size) collectWithIndex: [ :each :place | place \\ 251 ].
			connection send: #result id: index bytes: bytes.
			frame := connection nextFrame.
			self assert: frame id equals: index.
			self assert: frame bytes equals: bytes ]
]

{ #category : 'tests' }
DsHandshakeTest >> testLargeFrameBeforeTheProofIsRefused [

	| connection |
	connection := self connect.
	[ connection send: #answer id: 1 bytes: (ByteArray new: 1000000) ]
		on: ConnectionClosed
		do: [ :error | "The other side need not read it to refuse it" ].
	self assertRefused: 'closed the connection'
]

{ #category : 'tests' }
DsHandshakeTest >> testListenerThatDoesNotKnowTheSecretIsRefused [
	"The worker, too, wants to know who sends it code."

	| nonce connection |
	listener stop.
	listener := nil.
	connection := self pairDo: [ :other |
			              nonce := DsHandshake randomBytes: 32.
			              other send: #challenge id: 1 bytes: nonce.
			              other nextFrame.
			              other send: #proof id: 1 bytes: (DsHandshake randomBytes: 32) ].
	self should: [ (DsHandshake secret: self secret) join: connection as: 'send' name: 'worker' ] raise: DsRefused
]

{ #category : 'tests' }
DsHandshakeTest >> testObjectBeforeTheProofIsNotRead [
	"A stranger who sends an object at once is refused by the kind of the frame: its bytes are not decoded."

	self connect send: #result id: 1 object: (OrderedCollection with: 1).
	self assertRefused: 'speaks another protocol'
]

{ #category : 'tests' }
DsHandshakeTest >> testOtherProtocolIsRefused [

	self connect output sendData: 'GET / HTTP/1.1' , String crlf , String crlf.
	self assertRefused: 'closed the connection'
]

{ #category : 'tests' }
DsHandshakeTest >> testOtherSecretIsRefused [

	self should: [ (DsHandshake secret: self secret , '.') join: self connect as: 'send' name: 'stranger' ] raise: DsRefused.
	self assertRefused: 'does not know the secret'
]

{ #category : 'tests' }
DsHandshakeTest >> testSecretsDiffer [

	self deny: DsHandshake newSecret equals: DsHandshake newSecret.
	self assert: DsHandshake newSecret size equals: 64
]

{ #category : 'tests' }
DsHandshakeTest >> testShortSecretIsRefused [

	self should: [ DsHandshake secret: 'short' ] raise: DsError
]
