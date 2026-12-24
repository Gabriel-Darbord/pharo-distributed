"
I test what a worker does with the partitions that it keeps, without a pool.
"
Class {
	#name : 'DsKeptStoreTest',
	#superclass : 'TestCase',
	#instVars : [
		'directory',
		'store'
	],
	#category : 'Distributed-Tests-Core',
	#package : 'Distributed-Tests',
	#tag : 'Core'
}

{ #category : 'helpers' }
DsKeptStoreTest >> keep: id index: index bytes: count [
	"In two chunks. Answer whether there was room for them."

	^ self
		  keep: id
		  index: index
		  bytes: count
		  goesToDisk: true
]

{ #category : 'helpers' }
DsKeptStoreTest >> keep: id index: index bytes: count goesToDisk: aBoolean [

	| step |
	step := DsKeepStep
		        id: id
		        offset: 0
		        goesToDisk: aBoolean
		        limit: 100.
	(store reserve: count for: step) ifFalse: [ ^ false ].
	store add: (DsKeptData
			 id: id
			 index: index
			 chunks: {
					 (3 -> (ByteArray new: 10)).
					 (4 -> (ByteArray new: count - 10 withAll: id)) }
			 goesToDisk: aBoolean).
	^ true
]

{ #category : 'running' }
DsKeptStoreTest >> setUp [

	super setUp.
	directory := FileLocator temp asFileReference / ('distributed-test-' , UUID new asString).
	store := DsKeptStore directory: directory holder: #( 'storage' 'worker' ) memory: [ DsShortMemory new ]
]

{ #category : 'helpers' }
DsKeptStoreTest >> takeKinds [

	^ store takeChanges collect: [ :each | each first: 3 ]
]

{ #category : 'running' }
DsKeptStoreTest >> tearDown [

	directory ensureDeleteAll.
	super tearDown
]

{ #category : 'tests' }
DsKeptStoreTest >> testDropLeavesNothing [

	self keep: 1 index: 1 bytes: 60.
	self keep: 2 index: 1 bytes: 60.
	self assert: (directory / 'kept-1') exists.
	store drop: 1.
	store drop: 2.
	self deny: (directory / 'kept-1') exists.
	self assert: store bytes equals: 0.
	self assert: (store dataOf: 2 index: 1) isNil
]

{ #category : 'tests' }
DsKeptStoreTest >> testDroppedStaysDropped [
	"A task that ends after the drop puts nothing here."

	| file |
	store drop: 1.
	self keep: 1 index: 1 bytes: 60.
	self assert: store bytes equals: 0.
	file := store newFileOf: 1 index: 2.
	file write: #[ 1 2 3 ] rows: 1.
	file close.
	store
		addFile: file
		rows: 1
		for: (DsKeepStep
				 id: 1
				 offset: 0
				 goesToDisk: true
				 limit: nil)
		index: 2.
	self deny: (directory / 'kept-1') exists.
	self assertEmpty: store takeChanges
]

{ #category : 'tests' }
DsKeptStoreTest >> testOldestGivesItsPlace [

	self assert: (self keep: 1 index: 1 bytes: 40).
	self assert: (self keep: 2 index: 1 bytes: 40).
	store dataOf: 1 index: 1.
	self assert: (self keep: 3 index: 1 bytes: 40).
	self assert: self takeKinds equals: #( #( #memory 1 1 ) #( #memory 2 1 ) #( #disk 2 1 ) #( #memory 3 1 ) ).
	self assert: store bytes equals: 80.
	self assertEmpty: store takeChanges
]

{ #category : 'tests' }
DsKeptStoreTest >> testOldestIsForgottenWhenItDoesNotGoToDisk [

	self
		keep: 1
		index: 1
		bytes: 60
		goesToDisk: false.
	self keep: 2 index: 1 bytes: 60.
	self assert: self takeKinds equals: #( #( #memory 1 1 ) #( #gone 1 1 ) #( #memory 2 1 ) ).
	self deny: directory exists
]

{ #category : 'tests' }
DsKeptStoreTest >> testPartIsOfOneCut [
	"A partition that was computed again may have other chunks: who has read some of the first cut must not go on with the second one."

	| first second |
	self keep: 1 index: 1 bytes: 40.
	first := (store pieceOf: 1 index: 1) part.
	self assert: first chunkCount equals: 2.
	self assert: first rows equals: 7.
	self assert: (store chunk: 1 of: first) size equals: 10.
	self keep: 1 index: 1 bytes: 50.
	second := (store pieceOf: 1 index: 1) part.
	self assert: (store chunk: 2 of: first) isNil.
	self assert: (store chunk: 2 of: second) size equals: 40.
	self assert: store bytes equals: 50
]

{ #category : 'tests' }
DsKeptStoreTest >> testPartitionsOfOneCollectionDoNotPushEachOther [
	"A job that reads all of them in turn would find none."

	self assert: (self keep: 1 index: 1 bytes: 60).
	self deny: (self keep: 1 index: 2 bytes: 60).
	self assert: self takeKinds equals: #( #( #memory 1 1 ) )
]

{ #category : 'tests' }
DsKeptStoreTest >> testWhatIsTooLargePushesNothing [

	self keep: 1 index: 1 bytes: 60.
	self deny: (self keep: 2 index: 1 bytes: 101).
	self assert: (store dataOf: 1 index: 1) rows equals: 7
]
