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

	(store reserve: count for: (DsKeepStep id: id offset: 0 goesToDisk: aBoolean)) ifFalse: [ ^ false ].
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
	store := DsKeptStore directory: directory holder: #( 'storage' 'worker' ) memory: [ DsShortMemory new ].
	store limit: 100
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
DsKeptStoreTest >> testDiscardedFileGoesWhenNoTaskReadsIt [

	| path |
	self writeFileOf: 1 index: 1.
	path := (store pieceOf: 1 index: 1) part path.
	store discardFile: path.
	self assert: (store pieceOf: 1 index: 1) isNil.
	self assert: path asFileReference exists.
	store taskEnded.
	self deny: path asFileReference exists
]

{ #category : 'tests' }
DsKeptStoreTest >> testDiscardedFileGoesWhenNobodyReadsIt [
	"The one who reads it is another worker, so its task may end after mine."

	| file stream |
	self writeFileOf: 1 index: 1.
	file := (store pieceOf: 1 index: 1) part path asFileReference.
	stream := file binaryReadStream.
	[
		store discardFile: file fullName.
		store taskEnded ] ensure: [ stream close ].
	store taskEnded.
	self deny: file exists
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
DsKeptStoreTest >> testDroppedGoesWhenNobodyReadsIt [
	"On Windows a file stays while somebody reads it. On the other systems it goes at once."

	| stream |
	self writeFileOf: 1 index: 1.
	stream := (directory / 'kept-1') files first binaryReadStream.
	[
		store drop: 1.
		store taskEnded ] ensure: [ stream close ].
	store taskEnded.
	self deny: (directory / 'kept-1') exists
]

{ #category : 'tests' }
DsKeptStoreTest >> testDroppedIsForgottenWhenNoTaskRuns [
	"A pool may keep and drop for days."

	1 to: 50 do: [ :id |
			self keep: id index: 1 bytes: 60.
			self writeFileOf: id index: 2.
			store drop: id.
			store taskEnded ].
	self assertEmpty: (store instVarNamed: #dropped).
	self assertEmpty: (store instVarNamed: #files).
	self assertEmpty: (store instVarNamed: #entries).
	self assert: store bytes equals: 0
]

{ #category : 'tests' }
DsKeptStoreTest >> testDroppedStaysDropped [
	"A task that ends after the drop puts nothing here."

	store drop: 1.
	self keep: 1 index: 1 bytes: 60.
	self assert: store bytes equals: 0.
	self writeFileOf: 1 index: 2.
	self deny: (directory / 'kept-1') exists.
	self assertEmpty: store takeChanges
]

{ #category : 'tests' }
DsKeptStoreTest >> testFileThatIsGone [

	self writeFileOf: 1 index: 1.
	(directory / 'kept-1') files first ensureDelete.
	self assert: (store pieceOf: 1 index: 1) isNil.
	self writeFileOf: 1 index: 1.
	self assert: (store pieceOf: 1 index: 1) isNotNil.
	store forgetFile: (store pieceOf: 1 index: 1) part path.
	self assert: (store pieceOf: 1 index: 1) isNil
]

{ #category : 'tests' }
DsKeptStoreTest >> testLowerLimitPutsAway [
	"First what was not used for the longest time, of any collection."

	self keep: 1 index: 1 bytes: 30.
	self keep: 1 index: 2 bytes: 30.
	self
		keep: 2
		index: 1
		bytes: 30
		goesToDisk: false.
	store dataOf: 1 index: 1.
	store takeChanges.
	store limit: 60.
	store putAwayWhatIsOver.
	self assert: self takeKinds equals: #( #( #disk 1 2 ) ).
	self assert: store bytes equals: 60.
	store limit: 0.
	store putAwayWhatIsOver.
	self assert: self takeKinds equals: #( #( #gone 2 1 ) #( #disk 1 1 ) ).
	self assert: store bytes equals: 0.
	self deny: (self keep: 1 index: 3 bytes: 20)
]

{ #category : 'tests' }
DsKeptStoreTest >> testLowerLimitWhileATaskWrites [

	self assert: (store reserve: 60 for: (DsKeepStep id: 1 offset: 0 goesToDisk: true)).
	store limit: 10.
	store putAwayWhatIsOver.
	store add: (DsKeptData
			 id: 1
			 index: 1
			 chunks: { (1 -> (ByteArray new: 60)) }
			 goesToDisk: true).
	self assert: store bytes equals: 0.
	self assert: self takeKinds equals: #( #( #memory 1 1 ) #( #disk 1 1 ) )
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
DsKeptStoreTest >> testOneFileForAPartition [

	| part told |
	self writeFileOf: 1 index: 1.
	part := (store pieceOf: 1 index: 1) part.
	self writeFileOf: 1 index: 1.
	self keep: 1 index: 1 bytes: 60.
	self assert: (self keep: 2 index: 1 bytes: 60).
	self assert: (store pieceOf: 1 index: 1) part identicalTo: part.
	self assert: (directory / 'kept-1') files size equals: 1.
	told := store takeChanges select: [ :each | each first = #disk ] thenCollect: [ :each | each last ].
	self denyEmpty: told.
	told do: [ :each | self assert: each identicalTo: part ]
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
DsKeptStoreTest >> testRemoveDirectoriesOfUnknownCollections [

	#( 'kept-1/a' 'kept-2/b' 'kept-12/c' 'job-3/d' ) do: [ :each | (directory / each) ensureCreateFile ].
	DsKeptStore removeDirectoriesIn: directory besides: #( 1 ).
	self assertCollection: (directory directories collect: [ :each | each basename ]) hasSameElements: #( 'kept-1' 'job-3' ).
	self assert: (directory / 'kept-1' / 'a') exists.
	DsKeptStore removeDirectoriesIn: directory / 'nowhere' besides: #(  )
]

{ #category : 'tests' }
DsKeptStoreTest >> testRemoveWhatSomebodyElseRemoves [
	"The pool and all workers remove the same files. None may stop at what is gone already, or at a directory in which a task still writes."

	| target |
	target := directory / 'kept-1'.
	DsKeptStore removeDirectory: target.
	(target / 'a') ensureCreateFile.
	DsKeptStore tryToRemove: target / 'b'.
	DsKeptStore tryToRemove: target.
	self assert: (target / 'a') exists.
	DsKeptStore removeDirectory: target.
	self deny: target exists
]

{ #category : 'tests' }
DsKeptStoreTest >> testWhatIsTooLargePushesNothing [

	self keep: 1 index: 1 bytes: 60.
	self deny: (self keep: 2 index: 1 bytes: 101).
	self assert: (store dataOf: 1 index: 1) rows equals: 7
]

{ #category : 'helpers' }
DsKeptStoreTest >> writeFileOf: id index: index [

	| file |
	file := store newFileOf: id index: index.
	file write: #[ 1 2 3 ] rows: 1.
	file close.
	store addFile: file for: (DsKeepStep id: id offset: 0 goesToDisk: true) index: index
]
