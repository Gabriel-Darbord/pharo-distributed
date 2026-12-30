"
I am the output of the tasks that write their elements as the lines of a text file, one file for each partition. The file has another name until the job has ended well: a task that runs twice leaves one file only.
"
Class {
	#name : 'DsLineOutput',
	#superclass : 'DsOutput',
	#instVars : [
		'directory'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'instance creation' }
DsLineOutput class >> directory: aLocation [
	"What a FileReference answers to #distributedLocation."

	^ self new
		  setDirectory: aLocation;
		  yourself
]

{ #category : 'files' }
DsLineOutput >> createFileFor: aRun [
	"Answer a new file for a task, whose name tells that it is not complete."

	^ directory asFileReference / ('_{1}-{2}' format: {
			   aRun name.
			   (DsHandshake randomBytes: 6) hex })
]

{ #category : 'testing' }
DsLineOutput >> hasFilesOfItsOwn [

	^ true
]

{ #category : 'accessing' }
DsLineOutput >> label [

	^ 'write lines to ' , directory displayString
]

{ #category : 'files' }
DsLineOutput >> nameFiles: someNames [
	"Tell that the files are complete. They are in the order of the partitions."

	| parent |
	parent := directory asFileReference.
	someNames doWithIndex: [ :each :index |
		DsSystem current insist: [ parent / each renameTo: ('part-{1}.txt' format: { (index printPaddedWith: $0 to: 5) }) ] ]
]

{ #category : 'files' }
DsLineOutput >> removeUnfinished [
	"Remove the files that did not get their name."

	directory asFileReference files do: [ :each |
		(each basename beginsWith: '_') ifTrue: [ DsSystem current insist: [ each ensureDelete ] ] ]
]

{ #category : 'initialization' }
DsLineOutput >> setDirectory: aLocation [

	directory := aLocation
]

{ #category : 'accessing' }
DsLineOutput >> targetClass [

	^ DsLineTarget
]
