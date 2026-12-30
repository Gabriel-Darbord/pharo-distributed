"
I read pieces of files that are in the storage of other workers, from the DsDataServer of one of them.

The pool tells which workers have which storage, each time one joins or leaves. Workers of one machine that share a storage are asked one after the other, until one answers.

	fetcher := DsDataFetcher handshake: (DsTlsHandshake secret: aSecret) name: 'worker-1'.
	fetcher places: { ('storage' -> { { 'localhost'. 4000 } }) } asDictionary.
	fetcher read: 'a file' of: 'storage' from: 0 size: 100

I answer nil when nobody has the bytes: the file is lost, or whoever had it.

I keep a connection for the next request, but only when its answer has come. While a request runs I do not have its connection, so that an answer for a process that was stopped never goes to another one.
"
Class {
	#name : 'DsDataFetcher',
	#superclass : 'Object',
	#instVars : [
		'name',
		'places',
		'connections',
		'handshake',
		'lock'
	],
	#category : 'Distributed-Machines',
	#package : 'Distributed',
	#tag : 'Machines'
}

{ #category : 'instance creation' }
DsDataFetcher class >> handshake: aHandshake name: aString [

	^ self new
		  setHandshake: aHandshake name: aString;
		  yourself
]

{ #category : 'accessing' }
DsDataFetcher class >> timeLimit [
	"The seconds that a worker may say nothing before I ask another one, or give up."

	^ 30
]

{ #category : 'private' }
DsDataFetcher >> ask: aPlace for: aRequest [
	"Answer the bytes, or nil."

	^ self with: aPlace do: [ :connection |
			  | answer |
			  connection send: #fetch id: 0 object: aRequest.
			  answer := connection nextFrame.
			  answer kind = #data ifTrue: [ answer bytes ] ]
]

{ #category : 'private' }
DsDataFetcher >> askPlacesOf: aStorage for: aRequest [
	"One after the other, until one has it."

	(places at: aStorage ifAbsent: [ #(  ) ]) do: [ :place | (self ask: place for: aRequest) ifNotNil: [ :bytes | ^ bytes ] ].
	^ nil
]

{ #category : 'operations' }
DsDataFetcher >> canReach: aStorage [

	^ (places at: aStorage ifAbsent: [ #(  ) ]) anySatisfy: [ :place | (self with: place do: [ :connection | connection ]) isNotNil ]
]

{ #category : 'operations' }
DsDataFetcher >> chunk: anInteger of: aMemoryPart [
	"Answer the bytes, or nil when the worker does not have them any more."

	^ self askPlacesOf: aMemoryPart holder for: (aMemoryPart requestFor: anInteger)
]

{ #category : 'operations' }
DsDataFetcher >> close [

	lock critical: [
			connections do: [ :each | each close ].
			connections := Dictionary new ]
]

{ #category : 'private' }
DsDataFetcher >> connectTo: aPlace [

	| connection |
	connection := DsConnection to: aPlace first port: aPlace second timeout: 5.
	handshake join: connection as: DsDataServer role name: name.
	connection patience: self class timeLimit.
	^ connection
]

{ #category : 'operations' }
DsDataFetcher >> copy: aPath of: aStorage size: size to: aFile [
	"Bring a file in pieces, so that it need not fit in the memory. Answer whether all of it came."

	| position stream |
	position := 0.
	[
		DsRun open: [ stream := aFile binaryWriteStream ].
		[ position < size ] whileTrue: [
				| bytes |
				bytes := self
					         read: aPath
					         of: aStorage
					         from: position
					         size: (size - position min: 1024 * 1024).
				(bytes isNil or: [ bytes isEmpty ]) ifTrue: [ ^ false ].
				stream nextPutAll: bytes.
				position := position + bytes size ] ] ensure: [ stream ifNotNil: [ stream close ] ].
	^ true
]

{ #category : 'private' }
DsDataFetcher >> keep: aConnection for: aPlace [
	"Another process may have kept one for the same place meanwhile."

	lock critical: [
			connections at: aPlace ifPresent: [ :other | other close ].
			connections at: aPlace put: aConnection ]
]

{ #category : 'accessing' }
DsDataFetcher >> places: aDictionary [
	"For each storage, the addresses and ports of the workers that have it."

	places := aDictionary
]

{ #category : 'accessing' }
DsDataFetcher >> places: aDictionary poolHost: aHost [
	"As the pool gives them: a place without an address is on its machine, which I know under this name."

	self places: (aDictionary collect: [ :all |
				 all collect: [ :each |
						 {
							 (each first ifNil: [ aHost ]).
							 each second } ] ])
]

{ #category : 'operations' }
DsDataFetcher >> read: aPath of: aStorage from: position size: size [

	^ self askPlacesOf: aStorage for: {
			  #file.
			  aPath.
			  position.
			  size }
]

{ #category : 'initialization' }
DsDataFetcher >> setHandshake: aHandshake name: aString [

	handshake := aHandshake.
	name := aString.
	lock := DsLock new.
	places := Dictionary new.
	connections := Dictionary new
]

{ #category : 'private' }
DsDataFetcher >> with: aPlace do: aBlock [
	"Answer the value of the block, or nil when the network fails. Unless the block comes to its end, the connection is closed: something may still come over it."

	| connection isDone |
	isDone := false.
	^ DsUndisturbed
		  evaluate: [
				  [
					  | value |
					  lock critical: [ connection := connections removeKey: aPlace ifAbsent: [ nil ] ].
					  connection ifNil: [ connection := self connectTo: aPlace ].
					  value := aBlock value: connection.
					  isDone := true.
					  value ]
					  on: NetworkError , DsRefused
					  do: [ :error | nil ] ]
		  thenAlways: [
				  connection ifNotNil: [
						  isDone
							  ifTrue: [ self keep: connection for: aPlace ]
							  ifFalse: [ connection close ] ] ]
]
