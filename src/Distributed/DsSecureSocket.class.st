"
I am a socket whose data is encrypted on the network. A DsConnection uses me as it uses a Socket.

	secure := DsSecureSocket on: aSocket session: (context newSessionThatListens: false).
	secure shakeHands.
	secure sendSomeData: bytes startIndex: 1 count: bytes size for: 5

One process may send while another one receives. Data that somebody changed, repeated or left out on its way ends the connection with a DsTlsFailure: nothing of it is answered.
"
Class {
	#name : 'DsSecureSocket',
	#superclass : 'Object',
	#instVars : [
		'socket',
		'session',
		'plain',
		'plainStart',
		'plainEnd',
		'arriving',
		'leaving'
	],
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'accessing' }
DsSecureSocket class >> blockSize [
	"How much is encrypted at once: four records of TLS."

	^ 65536
]

{ #category : 'instance creation' }
DsSecureSocket class >> on: aSocket session: aDsTlsSession [

	^ self new
		  setSocket: aSocket session: aDsTlsSession;
		  yourself
]

{ #category : 'closing' }
DsSecureSocket >> closeAndDestroy: seconds [

	session free.
	socket closeAndDestroy: seconds
]

{ #category : 'private' }
DsSecureSocket >> flush [

	| count |
	[ (count := session takeOutputInto: leaving) = 0 ] whileFalse: [ self sendAll: count ]
]

{ #category : 'private' }
DsSecureSocket >> hasPlainData [
	"Decrypt the next record when all of it has come."

	plainStart > plainEnd ifTrue: [
			plainStart := 1.
			plainEnd := session decryptInto: plain ].
	^ plainStart <= plainEnd
]

{ #category : 'testing' }
DsSecureSocket >> isConnected [

	^ socket isConnected
]

{ #category : 'testing' }
DsSecureSocket >> isValid [

	^ socket isValid
]

{ #category : 'receiving' }
DsSecureSocket >> receiveDataInto: aByteArray startingAt: start [
	"Answer how many bytes came, at least one."

	| count |
	[ self hasPlainData ] whileFalse: [ self receivePlainData ].
	count := plainEnd - plainStart + 1 min: aByteArray size - start + 1.
	aByteArray
		replaceFrom: start
		to: start + count - 1
		with: plain
		startingAt: plainStart.
	plainStart := plainStart + count.
	^ count
]

{ #category : 'private' }
DsSecureSocket >> receiveMore [

	session receive: arriving count: self receiveSome
]

{ #category : 'private' }
DsSecureSocket >> receivePlainData [
	"Only when all plain data was taken."

	| count |
	count := self receiveSome.
	plainStart := 1.
	plainEnd := session receive: arriving count: count decryptInto: plain
]

{ #category : 'private' }
DsSecureSocket >> receiveSome [
	"Wait for bytes of the network. Answer how many came."

	| count |
	count := socket receiveDataInto: arriving startingAt: 1.
	count = 0 ifTrue: [ ConnectionClosed signal: 'The other side closed the connection' ].
	^ count
]

{ #category : 'accessing' }
DsSecureSocket >> remoteAddress [

	^ socket remoteAddress
]

{ #category : 'private' }
DsSecureSocket >> sendAll: count [
	"Wait until the other side has room, or is gone: once encrypted, all of it must go."

	| sent |
	sent := 0.
	[ sent < count ] whileTrue: [
			socket isConnected ifFalse: [ ConnectionClosed signal: 'The other side closed the connection' ].
			sent := sent + ([
				         socket
					         sendSomeData: leaving
					         startIndex: sent + 1
					         count: count - sent
					         for: 5 ]
				         on: ConnectionTimedOut
				         do: [ :error | 0 ]) ]
]

{ #category : 'sending' }
DsSecureSocket >> sendSomeData: aByteArray startIndex: start count: count for: seconds [
	"Answer how many bytes went. I wait longer than the seconds when the other side does not read: half of a record is of no use to it."

	| size |
	size := count min: self class blockSize.
	session encrypt: (aByteArray copyFrom: start to: start + size - 1) count: size.
	self flush.
	^ size
]

{ #category : 'accessing' }
DsSecureSocket >> session [

	^ session
]

{ #category : 'initialization' }
DsSecureSocket >> setSocket: aSocket session: aDsTlsSession [

	socket := aSocket.
	session := aDsTlsSession.
	plain := ByteArray new: 16384.
	plainStart := 1.
	plainEnd := 0.
	arriving := ByteArray new: self class blockSize.
	leaving := ByteArray new: self class blockSize
]

{ #category : 'handshake' }
DsSecureSocket >> shakeHands [
	"Signal DsTlsFailure when the other side has another secret, or none."

	[
		| isDone |
		isDone := [ session handshake ]
			          on: DsTlsFailure
			          do: [ :error |
					          self tellFailure.
					          error pass ].
		self flush.
		isDone ] whileFalse: [ self receiveMore ]
]

{ #category : 'private' }
DsSecureSocket >> tellFailure [
	"TLS has a message for it. Give the other side a moment to read it: closing at once, or with data left to read, would take it back."

	| end |
	[
		self flush.
		end := DateAndTime now + 1 second.
		[
			socket waitForDataFor: 1.
			(socket receiveDataInto: arriving startingAt: 1) > 0 and: [ DateAndTime now < end ] ] whileTrue ]
		on: DsConnection networkErrors
		do: [ :error | "It is gone already, or waits for us to go" ]
]

{ #category : 'receiving' }
DsSecureSocket >> waitForDataFor: seconds [

	[ self hasPlainData ] whileFalse: [
			socket waitForDataFor: seconds.
			self receivePlainData ]
]
