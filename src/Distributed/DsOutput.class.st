"
I say what a task does with the elements that its last step gives. I open a target, in the worker, which understands #adder, the block that takes an element, and #finish, which answers what the task answers.
"
Class {
	#name : 'DsOutput',
	#superclass : 'Object',
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'testing' }
DsOutput >> hasFilesOfItsOwn [
	"Whether my tasks write files for the user, outside the directories of the pool. If so, I understand #nameFiles: and #removeUnfinished."

	^ false
]

{ #category : 'accessing' }
DsOutput >> label [
	"Answer what a plan shows."

	^ self subclassResponsibility
]

{ #category : 'testing' }
DsOutput >> needsAll [
	"Whether a task gives me all its elements. If not, I stop it when I have enough."

	^ true
]

{ #category : 'operations' }
DsOutput >> openIn: aRun [
	"Answer a target for one task."

	^ self targetClass output: self run: aRun
]

{ #category : 'accessing' }
DsOutput >> targetClass [

	^ self subclassResponsibility
]
