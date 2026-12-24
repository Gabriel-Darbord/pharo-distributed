"
I am a kept partition in the memory of a worker, the holder. That worker reads it where it is, and another one asks it for each chunk.
"
Class {
	#name : 'DsMemoryPart',
	#superclass : 'Object',
	#instVars : [
		'holder',
		'id',
		'index',
		'serial',
		'chunkCount',
		'rows'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsMemoryPart class >> holder: aPlace data: aData [
	"The place is the storage and the name of the worker."

	^ self new
		  setHolder: aPlace data: aData;
		  yourself
]

{ #category : 'accessing' }
DsMemoryPart >> chunkCount [

	^ chunkCount
]

{ #category : 'accessing' }
DsMemoryPart >> holder [
	"The storage and the name of the worker."

	^ holder
]

{ #category : 'accessing' }
DsMemoryPart >> id [

	^ id
]

{ #category : 'accessing' }
DsMemoryPart >> index [

	^ index
]

{ #category : 'reading' }
DsMemoryPart >> readerIn: aRun [

	^ DsMemoryPartReader on: self in: aRun
]

{ #category : 'reading' }
DsMemoryPart >> requestFor: chunkNumber [
	"What a DsDataServer needs to answer a chunk."

	^ {
		  #kept.
		  self.
		  chunkNumber }
]

{ #category : 'accessing' }
DsMemoryPart >> rows [

	^ rows
]

{ #category : 'accessing' }
DsMemoryPart >> serial [
	"The same partition may be computed again, and cut in other chunks: I am of this one."

	^ serial
]

{ #category : 'initialization' }
DsMemoryPart >> setHolder: aPlace data: aData [

	holder := aPlace.
	id := aData id.
	index := aData index.
	serial := aData serial.
	chunkCount := aData chunks size.
	rows := aData rows
]
