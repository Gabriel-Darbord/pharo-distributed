"
I send pieces of the files in the storage of a worker to workers that have another storage. I work while the worker runs a task: who asks waits for me only.

	server := DsDataServer storage: aDirectory address: #[ 0 0 0 0 ] port: 0 handshake: (DsTlsHandshake secret: aSecret).
	server port.
	server stop

A DsDataFetcher asks. Both prove first that they know the secret. I read files of the storage and no others.
"
Class {
	#name : 'DsDataServer',
	#superclass : 'Object',
	#instVars : [
		'storage',
		'listener'
	],
	#category : 'Distributed-Machines',
	#package : 'Distributed',
	#tag : 'Machines'
}

{ #category : 'accessing' }
DsDataServer class >> role [
	"What a connection for data calls itself in the handshake."

	^ 'data'
]

{ #category : 'instance creation' }
DsDataServer class >> storage: aDirectory address: aByteArray port: anInteger handshake: aHandshake [

	^ self new
		  setStorage: aDirectory;
		  listenOn: aByteArray port: anInteger handshake: aHandshake;
		  yourself
]

{ #category : 'private' }
DsDataServer >> answer: aFrame on: aConnection [

	| bytes |
	bytes := [ self bytesFor: aFrame object ]
		         on: Error
		         do: [ :error | nil ].
	bytes ifNil: [ aConnection send: #missing id: aFrame id ] ifNotNil: [ aConnection send: #data id: aFrame id bytes: bytes ]
]

{ #category : 'private' }
DsDataServer >> bytesFor: aRequest [
	"The request has a path, a position and a size. Answer nil when it asks for what I do not give."

	| file |
	file := aRequest first asFileReference.
	(file canonicalize isContainedBy: storage) ifFalse: [ ^ nil ].
	^ file binaryReadStreamDo: [ :stream |
			  stream position: aRequest second.
			  stream next: aRequest third ]
]

{ #category : 'initialization' }
DsDataServer >> listenOn: aByteArray port: anInteger handshake: aHandshake [

	listener := DsListener
		            address: aByteArray
		            port: anInteger
		            handshake: aHandshake
		            do: [ :connection :role :name | self serve: connection as: role ]
]

{ #category : 'accessing' }
DsDataServer >> port [

	^ listener port
]

{ #category : 'accessing' }
DsDataServer >> refusals [

	^ listener refusals
]

{ #category : 'private' }
DsDataServer >> serve: aConnection as: aRole [
	"Until the other side closes the connection."

	[ aRole = self class role ] whileTrue: [
			| frame |
			frame := [ aConnection nextFrame ]
				         on: ConnectionClosed
				         do: [ :error | ^ aConnection close ].
			frame kind = #fetch ifFalse: [ ^ aConnection close ].
			self answer: frame on: aConnection ].
	aConnection close
]

{ #category : 'initialization' }
DsDataServer >> setStorage: aDirectory [

	storage := aDirectory
]

{ #category : 'operations' }
DsDataServer >> stop [

	listener stop
]
