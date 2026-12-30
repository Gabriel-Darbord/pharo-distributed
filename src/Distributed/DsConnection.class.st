"
I send and receive frames over sockets. A frame has a kind, a number, and bytes whose meaning depends on the kind. I never turn bytes into objects: who receives a frame decides that, once it knows who sent it.

	connection send: #task id: 42 bytes: #[ 1 2 3 ].
	frame := connection nextFrame.
	frame kind. frame id. frame bytes

Several processes may send; one reads. When the other side is gone, both signal ConnectionClosed.

Over one socket, the two sides must take turns. To send and receive at the same time I need two, one for each direction (#sendingOn:): the virtual machine keeps one interest for each socket, so a process that waits for data makes it forget that another one waits to send, and that one waits for ever once the buffers of the system are full.

After #encryptWith:listens: my frames go through TLS (see DsSecureSocket). A DsTlsHandshake does that before the first frame.
"
Class {
	#name : 'DsConnection',
	#superclass : 'Object',
	#instVars : [
		'writing',
		'input',
		'output',
		'patience',
		'isMidway'
	],
	#category : 'Distributed-Network',
	#package : 'Distributed',
	#tag : 'Network'
}

{ #category : 'accessing' }
DsConnection class >> networkErrors [
	"What a socket signals when the other side is gone, or when I was closed meanwhile. A DsTlsFailure is not among them: it says more."

	^ NetworkError - DsTlsFailure , PrimitiveFailed , SocketError
]

{ #category : 'instance creation' }
DsConnection class >> on: aSocket [

	aSocket setOption: 'TCP_NODELAY' value: 1.
	^ self new
		  setInput: aSocket output: aSocket;
		  yourself
]

{ #category : 'instance creation' }
DsConnection class >> to: anAddress port: aPort timeout: seconds [
	"The address is one of the network, as a ByteArray, or the name of a machine."

	| socket |
	socket := Socket newTCP.
	socket
		connectTo: (anAddress isString
				 ifTrue: [ NetNameResolver addressForName: anAddress timeout: seconds ]
				 ifFalse: [ anAddress ])
		port: aPort
		waitForConnectionFor: seconds.
	^ self on: socket
]

{ #category : 'closing' }
DsConnection >> close [

	{
		input.
		output } asSet do: [ :socket | socket closeAndDestroy: 0 ]
]

{ #category : 'closing' }
DsConnection >> closeAfter: seconds unless: aBlock [
	"Close me later when the block, evaluated then, does not answer true. Who waits for me gets ConnectionClosed."

	[
		seconds seconds wait.
		aBlock value ifFalse: [ self close ] ] forkAt: Processor lowIOPriority named: 'Time limit of a connection'
]

{ #category : 'converting' }
DsConnection >> encryptWith: aDsTlsContext listens: aBoolean [
	"From now on all that goes through me is encrypted. The other side does the same, and one of the two listens. Signal DsTlsFailure when it has another secret, or none."

	| secure |
	secure := DsSecureSocket on: input session: (aDsTlsContext newSessionThatListens: aBoolean).
	input := secure.
	output := secure.
	[ secure shakeHands ]
		on: self class networkErrors
		do: [ :error | self signalClosed ]
]

{ #category : 'private' }
DsConnection >> headerFor: aByte id: anInteger size: size [

	| header |
	header := ByteArray new: self headerSize.
	header at: 1 put: aByte.
	self
		store: anInteger
		in: header
		at: 2
		size: 4.
	self
		store: size
		in: header
		at: 6
		size: 5.
	^ header
]

{ #category : 'private' }
DsConnection >> headerSize [

	^ 10
]

{ #category : 'private' }
DsConnection >> integerFrom: aByteArray at: start size: size [

	^ (start to: start + size - 1) inject: 0 into: [ :value :index | value << 8 + (aByteArray at: index) ]
]

{ #category : 'testing' }
DsConnection >> isConnected [

	^ input isValid and: [ output isValid and: [ input isConnected and: [ output isConnected ] ] ]
]

{ #category : 'private' }
DsConnection >> next: size [

	| result received count |
	result := ByteArray new: size.
	received := 0.
	[ received < size ] whileTrue: [
			count := [
				         patience ifNotNil: [ input waitForDataFor: patience ].
				         input receiveDataInto: result startingAt: received + 1 ]
				         on: self class networkErrors
				         do: [ :error | self signalClosed ].
			count = 0 ifTrue: [ self signalClosed ].
			received := received + count ].
	^ result
]

{ #category : 'receiving' }
DsConnection >> nextFrame [
	"Wait for a frame, as long as it takes."

	^ self nextFrameUpTo: SmallInteger maxVal
]

{ #category : 'receiving' }
DsConnection >> nextFrameUpTo: maximumSize [
	"A frame from a side that has not proved to know the secret must be small: its size is read before memory is given to it.
	When a process is stopped while it waits here, nobody knows how much of the frame it has read. So the connection ends at the next question."

	| header size kind bytes |
	isMidway ifTrue: [
			self close.
			ConnectionClosed signal: 'A process was stopped while it read from this connection' ].
	isMidway := true.
	header := self next: self headerSize.
	kind := DsFrame kindOf: header first.
	size := self integerFrom: header at: 6 size: 5.
	(kind isNil or: [ size > maximumSize ]) ifTrue: [
			self close.
			ConnectionClosed signal: 'What came is no frame of this library, or a frame larger than it may be' ].
	bytes := self next: size.
	isMidway := false.
	^ DsFrame kind: kind id: (self integerFrom: header at: 2 size: 4) bytes: bytes
]

{ #category : 'accessing' }
DsConnection >> output [

	^ output
]

{ #category : 'receiving' }
DsConnection >> patience: secondsOrNil [
	"How long the other side may send nothing while I wait for a frame. Then the connection counts as closed."

	patience := secondsOrNil
]

{ #category : 'accessing' }
DsConnection >> remoteAddress [

	^ input remoteAddress
]

{ #category : 'sending' }
DsConnection >> send: aKind id: anInteger [

	self send: aKind id: anInteger bytes: #[  ]
]

{ #category : 'sending' }
DsConnection >> send: aKind id: anInteger bytes: aByteArray [
	"DsFrame class>>#kinds lists the kinds. When the process that sends is stopped, the frame still goes as a whole, or not at all when its turn had not come."

	| header |
	header := self headerFor: (DsFrame byteOf: aKind) id: anInteger size: aByteArray size.
	writing critical: [
			aByteArray size < self smallSize
				ifTrue: [ self write: header , aByteArray ]
				ifFalse: [
						self write: header.
						self write: aByteArray ] ]
]

{ #category : 'sending' }
DsConnection >> send: aKind id: anInteger object: anObject [

	self send: aKind id: anInteger bytes: (DsSerializer bytesOf: anObject)
]

{ #category : 'converting' }
DsConnection >> sendingOn: aConnection [
	"Answer a connection that receives where I do and sends where the other one does."

	^ self class new
		  setInput: input output: aConnection output;
		  yourself
]

{ #category : 'initialization' }
DsConnection >> setInput: aSocket output: anotherSocket [

	input := aSocket.
	output := anotherSocket.
	isMidway := false.
	writing := DsLock new
]

{ #category : 'private' }
DsConnection >> signalClosed [

	ConnectionClosed signal: 'The other side closed the connection'
]

{ #category : 'private' }
DsConnection >> smallSize [
	"Up to this size, copying the bytes behind the header costs less than a second call of the system."

	^ 16384
]

{ #category : 'private' }
DsConnection >> store: anInteger in: aByteArray at: start size: size [

	1 to: size do: [ :index | aByteArray at: start + index - 1 put: (anInteger >> (size - index * 8) bitAnd: 255) ]
]

{ #category : 'private' }
DsConnection >> write: aByteArray [
	"Wait until the other side has room, or is gone: how long it may stay silent is decided elsewhere."

	| sent size |
	sent := 0.
	size := aByteArray size.
	[ sent < size ] whileTrue: [ sent := sent + (self writeSome: aByteArray from: sent + 1) ]
]

{ #category : 'private' }
DsConnection >> writeSome: aByteArray from: start [
	"Answer how many bytes went: none when the other side does not read."

	self isConnected ifFalse: [ self signalClosed ].
	^ [
		  [
			  output
				  sendSomeData: aByteArray
				  startIndex: start
				  count: aByteArray size - start + 1
				  for: 5 ]
			  on: ConnectionTimedOut
			  do: [ :error | 0 ] ]
		  on: self class networkErrors
		  do: [ :error | self signalClosed ]
]
